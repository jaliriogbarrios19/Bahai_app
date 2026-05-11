// Supabase Edge Function: Stripe Webhook
// Handles Stripe checkout.session.completed events.
// Credits the user's billing account with the paid amount.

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

    const stripeSecretKey = Deno.env.get("STRIPE_SECRET_KEY") ?? "";
    const stripeSignature = req.headers.get("stripe-signature") ?? "";
    const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET") ?? "";

    const body = await req.text();

    // Verify webhook signature
    // NOTE: In production, use stripe.webhooks.constructEvent()
    // For now, parse the raw body
    let event;
    try {
      event = JSON.parse(body);
    } catch {
      // Use Stripe SDK for signature verification in production
      // const stripe = new Stripe(stripeSecretKey);
      // event = await stripe.webhooks.constructEventAsync(body, stripeSignature, webhookSecret);
      throw new Error("Webhook verification not configured");
    }

    // Handle checkout.session.completed
    if (event.type === "checkout.session.completed") {
      const session = event.data.object;
      const userId = session.metadata?.user_id;
      const amount = (session.amount_total ?? 0) / 100; // cents to dollars

      if (!userId || amount <= 0) {
        return new Response(JSON.stringify({ error: "Invalid session data" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      // Find user's billing account
      const { data: account, error: accountError } = await supabaseClient
        .from("billing_accounts")
        .select("id, balance, lifetime_topup")
        .eq("user_id", userId)
        .single();

      if (accountError || !account) {
        return new Response(JSON.stringify({ error: "Billing account not found" }), {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const newBalance = Number(account.balance) + amount;
      const newLifetimeTopup = Number(account.lifetime_topup) + amount;

      // Update account
      await supabaseClient
        .from("billing_accounts")
        .update({
          balance: newBalance.toFixed(4),
          lifetime_topup: newLifetimeTopup.toFixed(4),
          last_topup_at: new Date().toISOString(),
          status: "active", // Reactivate if suspended
        })
        .eq("id", account.id);

      // Record transaction
      await supabaseClient.from("billing_transactions").insert({
        account_id: account.id,
        type: "topup",
        amount: amount,
        balance_after: newBalance.toFixed(4),
        provider: "stripe",
        provider_txn_id: session.payment_intent,
        description: `Top-up: $${amount.toFixed(2)} via Stripe`,
        metadata: {
          session_id: session.id,
          payment_intent: session.payment_intent,
        },
      });

      return new Response(
        JSON.stringify({ success: true, new_balance: newBalance.toFixed(4) }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Handle charge.refunded
    if (event.type === "charge.refunded") {
      const charge = event.data.object;
      // Handle refund logic
    }

    return new Response(JSON.stringify({ received: true }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
