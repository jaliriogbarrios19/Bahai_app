// Supabase Edge Function: LLM Proxy (Billed Mode)
// Proxies chat completions to OpenRouter API, deducts from user's billing account.
// Supports Mistral Small 3.1 24B (default) and Qwen 2.5 14B (fallback).

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const OPENROUTER_API_URL = "https://openrouter.ai/api/v1/chat/completions";
const SITE_URL = "https://bahai.app";
const SITE_NAME = "Bahá'í Community App";
const MARKUP_MULTIPLIER = 1.01;

// Pricing per 1M tokens (OpenRouter)
const PRICING: Record<string, { input: number; output: number }> = {
  "mistralai/mistral-small-3.1-24b-instruct-2503": { input: 0.10, output: 0.30 },
  "qwen/qwen-2.5-14b-instruct": { input: 0.10, output: 0.15 },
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

    const openrouterApiKey = Deno.env.get("OPENROUTER_API_KEY") ?? "";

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

    const { model, messages, temperature, max_tokens } = await req.json();

    if (!model || !messages) {
      return new Response(JSON.stringify({ error: "Missing model or messages" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Check billing account
    const { data: account, error: accountError } = await supabaseClient
      .from("billing_accounts")
      .select("id, balance, status")
      .eq("user_id", user.id)
      .single();

    if (accountError || !account) {
      return new Response(JSON.stringify({ error: "Billing account not found" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const balance = Number(account.balance);
    if (account.status !== "active") {
      return new Response(
        JSON.stringify({ error: "Cuenta suspendida. Contacta al administrador." }),
        { status: 402, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Estimate cost
    const pricing = PRICING[model] || PRICING["mistralai/mistral-small-3.1-24b-instruct-2503"];
    const estimatedInputTokens = JSON.stringify(messages).length / 4;
    const estimatedOutputTokens = max_tokens || 4096;
    const estimatedCost =
      ((estimatedInputTokens / 1_000_000) * pricing.input +
        (estimatedOutputTokens / 1_000_000) * pricing.output) *
      MARKUP_MULTIPLIER;

    if (balance < estimatedCost) {
      return new Response(
        JSON.stringify({
          error: `Saldo insuficiente. Costo estimado: $${estimatedCost.toFixed(6)}. Saldo: $${balance.toFixed(4)}`,
        }),
        { status: 402, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Call OpenRouter API
    const llmResp = await fetch(OPENROUTER_API_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${openrouterApiKey}`,
        "HTTP-Referer": SITE_URL,
        "X-Title": SITE_NAME,
      },
      body: JSON.stringify({
        model,
        messages,
        temperature: temperature || 0.7,
        max_tokens: max_tokens || 4096,
        stream: false,
      }),
    });

    if (!llmResp.ok) {
      const err = await llmResp.json();
      console.error("OpenRouter API error:", err.error?.message || "Unknown error");
      throw new Error("AI service unavailable. Please try again later.");
    }

    const llmData = await llmResp.json();
    const usage = llmData.usage;
    const inputTokens = usage?.prompt_tokens || 0;
    const outputTokens = usage?.completion_tokens || 0;

    // Calculate actual cost
    const actualCost =
      ((inputTokens / 1_000_000) * pricing.input +
        (outputTokens / 1_000_000) * pricing.output) *
      MARKUP_MULTIPLIER;

    const costRounded = Math.round(actualCost * 1_000_000) / 1_000_000;

    // Atomic deduction: only update if balance >= cost (prevents double-spend)
    const newBalance = balance - costRounded;
    const { error: updateError } = await supabaseClient
      .from("billing_accounts")
      .update({
        balance: Number(newBalance.toFixed(4)),
        status: newBalance <= 0 ? "suspended" : "active",
      })
      .eq("id", account.id)
      .gte("balance", costRounded);

    if (updateError) {
      console.error("Balance update error:", updateError);
      throw new Error("Billing update failed. Please try again.");
    }

    // Record transaction
    await supabaseClient.from("billing_transactions").insert({
      account_id: account.id,
      type: "token_deduction",
      amount: -costRounded,
      balance_after: Number(newBalance.toFixed(4)),
      tokens_consumed: inputTokens + outputTokens,
      provider: "openrouter",
      description: `${model}: ${inputTokens} in + ${outputTokens} out tokens`,
    });

    return new Response(
      JSON.stringify({
        ...llmData,
        billing: {
          cost: costRounded,
          balance: Number(newBalance.toFixed(4)),
          inputTokens,
          outputTokens,
        },
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("LLM proxy error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
