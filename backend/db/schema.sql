-- Dijital Fiş ve Garanti Takip Uygulaması - PostgreSQL Şeması

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  plan_tier TEXT NOT NULL DEFAULT 'free' CHECK (plan_tier IN ('free', 'pro', 'corporate')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS receipts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  receipt_id TEXT NOT NULL,
  source_type TEXT NOT NULL CHECK (source_type IN ('dynamic_qr', 'e_arsiv', 'ocr')),
  merchant TEXT NOT NULL,
  branch_code TEXT,
  ettn TEXT,
  vkn TEXT,
  timestamp TIMESTAMPTZ NOT NULL,
  currency TEXT NOT NULL DEFAULT 'TRY',
  total NUMERIC(12, 2) NOT NULL,
  tax_total NUMERIC(12, 2) NOT NULL DEFAULT 0,
  image_url TEXT,
  raw_payload JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, receipt_id)
);

CREATE INDEX IF NOT EXISTS idx_receipts_user_time ON receipts(user_id, timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_receipts_merchant ON receipts(user_id, merchant);

CREATE TABLE IF NOT EXISTS receipt_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  receipt_fk UUID NOT NULL REFERENCES receipts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  normalized_name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Diğer',
  qty NUMERIC(10, 3) NOT NULL DEFAULT 1,
  unit_price NUMERIC(12, 2) NOT NULL,
  vat_rate NUMERIC(5, 2) NOT NULL DEFAULT 1,
  line_total NUMERIC(12, 2) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_items_normalized_name ON receipt_items(normalized_name);
CREATE INDEX IF NOT EXISTS idx_items_category ON receipt_items(category);

CREATE TABLE IF NOT EXISTS warranties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  receipt_fk UUID REFERENCES receipts(id) ON DELETE SET NULL,
  item_name TEXT NOT NULL,
  merchant TEXT NOT NULL,
  purchase_date DATE NOT NULL,
  warranty_months INT NOT NULL DEFAULT 24 CHECK (warranty_months IN (12, 24, 36)),
  warranty_end_date DATE NOT NULL,
  return_deadline_date DATE NOT NULL,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_warranties_user_end ON warranties(user_id, warranty_end_date ASC);

CREATE TABLE IF NOT EXISTS qr_tokens (
  token TEXT PRIMARY KEY,
  receipt_payload JSONB NOT NULL,
  signature TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
