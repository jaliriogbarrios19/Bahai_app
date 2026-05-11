// Supabase Edge Function: DeepSeek Proxy (Billed Mode)
// Proxies chat completions to DeepSeek API, deducts from user's billing account.
// Applies 1.01x markup on base DeepSeek pricing.

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const DEEPSEEK_API_URL = "https://api.deepseek.com/v1/chat/completions";
const MARKUP_MULTIPLIER = 1.01;

// Pricing per 1M tokens
const PRICING: Record<string, { input: number; output: number }> = {
  "deepseek-flash": { input: 0.14, output: 0.28 },
  "deepseek-pro": { input: 0.55, output: 1.10 },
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

    const deepseekApiKey = Deno.env.get("DEEPSEEK_API_KEY") ?? "";

    // Authenticate user
    const authHeader = req.headers.get("Authorization")!;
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

    // Check billing account balance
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

    if (account.status !== "active") {
      return new Response(
        JSON.stringify({ error: "Cuenta suspendida. Contacta al administrador." }),
        { status: 402, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Estimate cost before calling (rough: assume max response tokens)
    const pricing = PRICING[model] || PRICING["deepseek-flash"];
    const estimatedInputTokens = JSON.stringify(messages).length / 4; // rough estimate
    const estimatedOutputTokens = max_tokens || 4096;
    const estimatedCost =
      ((estimatedInputTokens / 1_000_000) * pricing.input +
        (estimatedOutputTokens / 1_000_000) * pricing.output) *
      MARKUP_MULTIPLIER;

    if (account.balance < estimatedCost) {
      return new Response(
        JSON.stringify({
          error: `Saldo insuficiente. Costo estimado: $${estimatedCost.toFixed(6)}. Saldo: $${Number(account.balance).toFixed(4)}`,
        }),
        { status: 402, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Call DeepSeek API
    const deepseekResp = await fetch(DEEPSEEK_API_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${deepseekApiKey}`,
      },
      body: JSON.stringify({
        model,
        messages,
        temperature: temperature || 0.7,
        max_tokens: max_tokens || 4096,
        stream: false,
      }),
    });

    if (!deepseekResp.ok) {
      const err = await deepseekResp.json();
      throw new Error(err.error?.message || "DeepSeek API error");
    }

    const deepseekData = await deepseekResp.json();
    const usage = deepseekData.usage;
    const inputTokens = usage?.prompt_tokens || 0;
    const outputTokens = usage?.completion_tokens || 0;

    // Calculate actual cost
    const actualCost =
      ((inputTokens / 1_000_000) * pricing.input +
        (outputTokens / 1_000_000) * pricing.output) *
      MARKUP_MULTIPLIER;

    const costRounded = Math.round(actualCost * 1_000_000) / 1_000_000; // 6 decimal places

    // Deduct from balance
    const newBalance = Number(account.balance) - costRounded;

    const { error: updateError } = await supabaseClient
      .from("billing_accounts")
      .update({
        balance: newBalance.toFixed(4),
        lifetime_consumed: supabaseClient.rpc("increment_lifetime_consumed", {
          p_account_id: account.id,
          p_amount: costRounded,
        }),
        status: newBalance <= 0 ? "suspended" : "active",
      })
      .eq("id", account.id);

    // Record transaction
    await supabaseClient.from("billing_transactions").insert({
      account_id: account.id,
      type: "token_deduction",
      amount: -costRounded,
      balance_after: newBalance.toFixed(4),
      tokens_consumed: inputTokens + outputTokens,
      provider: "deepseek",
      description: `${model}: ${inputTokens} in + ${outputTokens} out tokens`,
    });

    return new Response(
      JSON.stringify({
        ...deepseekData,
        billing: {
          cost: costRounded,
          balance: newBalance.toFixed(4),
          inputTokens,
          outputTokens,
        },
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
