// Supabase Edge Function: Transcribe audio
// Proxies audio transcription to Deepgram/Gladia/AssemblyAI
// Uses user's stored API key (encrypted) for BYO-API mode

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    );

    // Authenticate user
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const token = authHeader.replace("Bearer ", "");
    const {
      data: { user },
    } = await supabaseClient.auth.getUser(token);

    if (!user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { audioUrl, provider, apiKeyId } = await req.json();

    if (!audioUrl || !provider) {
      return new Response(JSON.stringify({ error: "Missing audioUrl or provider" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Verify file ownership — prevent horizontal privilege escalation
    const { data: audioRecord } = await supabaseClient
      .from("diary_audio")
      .select("user_id")
      .eq("audio_url", audioUrl)
      .single();

    if (!audioRecord || audioRecord.user_id !== user.id) {
      return new Response(JSON.stringify({ error: "Forbidden" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Fetch user's API key if using BYO-API mode
    let apiKey: string | null = null;
    if (apiKeyId) {
      const { data: keyData } = await supabaseClient
        .from("user_api_keys")
        .select("encrypted_key")
        .eq("id", apiKeyId)
        .eq("user_id", user.id)
        .single();

      if (keyData) {
        // Decrypt using pgcrypto (key is stored encrypted in DB)
        const { data: decrypted } = await supabaseClient.rpc("decrypt_api_key", {
          encrypted: keyData.encrypted_key,
        });
        apiKey = decrypted;
      }
    }

    if (!apiKey) {
      return new Response(JSON.stringify({ error: "API key not configured" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Download the audio file from Supabase Storage
    const { data: audioData } = await supabaseClient.storage
      .from("diary_audio")
      .download(audioUrl);

    if (!audioData) {
      throw new Error("Failed to download audio file");
    }

    // Transcribe based on provider
    let transcript: string;
    switch (provider) {
      case "deepgram":
        transcript = await transcribeDeepgram(audioData, apiKey);
        break;
      case "gladia":
        transcript = await transcribeGladia(audioData, apiKey);
        break;
      case "assemblyai":
      default:
        transcript = await transcribeAssemblyAI(audioUrl, apiKey);
        break;
    }

    return new Response(JSON.stringify({ transcript, status: "transcribed" }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    console.error("Transcription error:", error);
    return new Response(
      JSON.stringify({ error: "Transcription failed" }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

async function transcribeDeepgram(audio: Blob, apiKey: string): Promise<string> {
  const resp = await fetch("https://api.deepgram.com/v1/listen?language=es&punctuate=true", {
    method: "POST",
    headers: {
      Authorization: `Token ${apiKey}`,
      "Content-Type": "audio/mp4",
    },
    body: audio,
  });
  const json = await resp.json();
  return json.results?.channels[0]?.alternatives[0]?.transcript ?? "";
}

async function transcribeGladia(audio: Blob, apiKey: string): Promise<string> {
  const formData = new FormData();
  formData.append("audio", audio, "recording.m4a");
  formData.append("language", "es");

  const resp = await fetch("https://api.gladia.io/v2/transcription", {
    method: "POST",
    headers: { "x-gladia-key": apiKey },
    body: formData,
  });
  const json = await resp.json();
  return json.result?.transcription?.full_transcript ?? "";
}

async function transcribeAssemblyAI(audioUrl: string, apiKey: string): Promise<string> {
  // Submit
  const submitResp = await fetch("https://api.assemblyai.com/v2/transcript", {
    method: "POST",
    headers: {
      authorization: apiKey,
      "content-type": "application/json",
    },
    body: JSON.stringify({ audio_url: audioUrl, language_code: "es" }),
  });
  if (!submitResp.ok) {
    throw new Error("Transcription service unavailable");
  }
  const { id } = await submitResp.json();

  // Poll
  for (let i = 0; i < 60; i++) {
    const pollResp = await fetch(`https://api.assemblyai.com/v2/transcript/${id}`, {
      headers: { authorization: apiKey },
    });
    const pollJson = await pollResp.json();
    if (pollJson.status === "completed") return pollJson.text;
    if (pollJson.status === "error") throw new Error("Transcription failed: " + pollJson.error);
    await new Promise((r) => setTimeout(r, 3000));
  }
  throw new Error("Transcription timed out");
}
