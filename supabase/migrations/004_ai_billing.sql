-- Migration 004: AI Chat, API Keys & Billing
-- Bahá'í Community App

-- ============================================================
-- USER API KEYS (encrypted at rest)
-- ============================================================
CREATE TABLE user_api_keys (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  provider VARCHAR(50) NOT NULL,               -- 'deepgram','gladia','assemblyai','deepseek','openai'
  key_label TEXT,                              -- User-friendly name
  encrypted_key TEXT NOT NULL,                 -- pgcrypto-encrypted API key
  is_active BOOLEAN DEFAULT true,
  last_used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, provider, key_label)
);

-- ============================================================
-- AI CHAT SESSIONS
-- ============================================================
CREATE TABLE ai_chat_sessions (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  grouping_id UUID,                            -- Optional: context from a specific grouping
  title TEXT DEFAULT 'Nueva conversación',
  model VARCHAR(50) DEFAULT 'mistralai/mistral-small-3.1-24b-instruct-2503',
  mode VARCHAR(20) DEFAULT 'byo_api',         -- 'byo_api' or 'billed'
  indexable_folders TEXT[] DEFAULT '{}',       -- Which diary folders are indexed
  indexable_groupings UUID[] DEFAULT '{}',     -- Which groupings are indexed (with consent)
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- AI CHAT MESSAGES
-- ============================================================
CREATE TABLE ai_chat_messages (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES ai_chat_sessions(id) ON DELETE CASCADE,
  role VARCHAR(10) NOT NULL CHECK (role IN ('user', 'assistant', 'system')),
  content TEXT NOT NULL,
  tokens_used INTEGER DEFAULT 0,
  model VARCHAR(50),
  sources JSONB DEFAULT '[]'::jsonb,           -- [{ "type":"diary","id":"...","title":"...","snippet":"..." }]
  cost_tokens DECIMAL(10, 6) DEFAULT 0,       -- Cost in platform tokens (for billed mode)
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- BILLING ACCOUNTS
-- ============================================================
CREATE TABLE billing_accounts (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  balance DECIMAL(14, 4) DEFAULT 0.0000,
  currency VARCHAR(3) DEFAULT 'USD',
  last_topup_at TIMESTAMPTZ,
  lifetime_topup DECIMAL(14, 4) DEFAULT 0.0000,
  lifetime_consumed DECIMAL(14, 4) DEFAULT 0.0000,
  status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'closed')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id)
);

-- ============================================================
-- BILLING TRANSACTIONS
-- ============================================================
CREATE TABLE billing_transactions (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  account_id UUID NOT NULL REFERENCES billing_accounts(id) ON DELETE CASCADE,
  type VARCHAR(20) NOT NULL CHECK (type IN ('topup', 'token_deduction', 'refund', 'adjustment')),
  amount DECIMAL(14, 4) NOT NULL,
  balance_after DECIMAL(14, 4) NOT NULL,
  tokens_consumed INTEGER DEFAULT 0,
  provider VARCHAR(50),                        -- 'deepseek','stripe','paypal'
  provider_txn_id TEXT,                        -- Stripe payment intent ID, etc.
  description TEXT,
  metadata JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- PRICE CONFIGURATION
-- ============================================================
CREATE TABLE pricing_config (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  provider VARCHAR(50) NOT NULL,               -- 'deepseek'
  model VARCHAR(50) NOT NULL,                  -- 'deepseek-flash','deepseek-pro'
  unit VARCHAR(20) NOT NULL DEFAULT '1M_tokens',
  base_price_usd DECIMAL(14, 8) NOT NULL,      -- Provider's base price
  markup_multiplier DECIMAL(6, 4) DEFAULT 1.0100,
  effective_price_usd DECIMAL(14, 8) GENERATED ALWAYS AS (base_price_usd * markup_multiplier) STORED,
  is_active BOOLEAN DEFAULT true,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(provider, model)
);

-- Seed initial pricing (OpenRouter via llm-proxy)
INSERT INTO pricing_config (provider, model, base_price_usd) VALUES
  ('openrouter', 'mistralai/mistral-small-3.1-24b-instruct-2503', 0.1000),
  ('openrouter', 'qwen/qwen-2.5-14b-instruct', 0.1000);

-- ============================================================
-- AUTO-CREATE BILLING ACCOUNT ON USER SIGNUP
-- ============================================================
CREATE OR REPLACE FUNCTION create_billing_account()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.billing_accounts (user_id)
  VALUES (NEW.id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_profile_created
  AFTER INSERT ON profiles
  FOR EACH ROW EXECUTE FUNCTION create_billing_account();

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_api_keys_user ON user_api_keys(user_id);
CREATE INDEX idx_api_keys_provider ON user_api_keys(user_id, provider);
CREATE INDEX idx_chat_sessions_user ON ai_chat_sessions(user_id, updated_at DESC);
CREATE INDEX idx_chat_messages_session ON ai_chat_messages(session_id, created_at);
CREATE INDEX idx_billing_accounts_user ON billing_accounts(user_id);
CREATE INDEX idx_billing_transactions_account ON billing_transactions(account_id, created_at DESC);
CREATE INDEX idx_pricing_active ON pricing_config(provider, model) WHERE is_active;

-- ============================================================
-- TRIGGERS
-- ============================================================
CREATE TRIGGER trg_chat_sessions_updated_at BEFORE UPDATE ON ai_chat_sessions FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER trg_billing_accounts_updated_at BEFORE UPDATE ON billing_accounts FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
