-- Migration 007: Top-up Requests & Exchange Rates
-- Manual payment reconciliation system (bank transfer + USDT TRC-20)

CREATE TABLE top_up_requests (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount_bs DECIMAL(14, 2) NOT NULL,
  amount_usd DECIMAL(10, 4) NOT NULL,
  currency_used VARCHAR(5) DEFAULT 'Bs',
  method VARCHAR(20) NOT NULL CHECK (method IN ('bank_transfer', 'usdt_trc20')),
  -- Bank transfer
  bank_name TEXT,
  reference_number TEXT,
  -- USDT
  wallet_address TEXT,
  txid TEXT,
  network VARCHAR(10),
  -- Status
  status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by UUID REFERENCES auth.users(id),
  reviewed_at TIMESTAMPTZ,
  rejection_reason TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_topup_user ON top_up_requests(user_id, created_at DESC);
CREATE INDEX idx_topup_pending ON top_up_requests(status) WHERE status = 'pending';

CREATE TABLE exchange_rates (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  rate_bs_per_usd DECIMAL(14, 2) NOT NULL,
  set_by UUID NOT NULL REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_exchange_rate_latest ON exchange_rates(created_at DESC);
