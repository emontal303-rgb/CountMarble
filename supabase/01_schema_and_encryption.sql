-- ============================================================================
-- CountMarble ERP — 01: Multi-Tenant Schema, Encryption & Integrity Triggers
-- Target Supabase Project: https://tzhxoutkaaeluewrazri.supabase.co
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. High-Security Column Encryption Helpers (AES-256 via pgcrypto)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cm_encrypt_text(p_plain TEXT, p_secret TEXT)
RETURNS BYTEA
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF p_plain IS NULL THEN RETURN NULL; END IF;
  RETURN pgp_sym_encrypt(p_plain, p_secret, 'cipher-algo=aes256, compress-algo=1');
END;
$$;

CREATE OR REPLACE FUNCTION public.cm_decrypt_text(p_cipher BYTEA, p_secret TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF p_cipher IS NULL THEN RETURN NULL; END IF;
  RETURN pgp_sym_decrypt(p_cipher, p_secret);
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. Tenants (Companies / Master License Holders)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.tenants (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_name TEXT NOT NULL DEFAULT 'CountMarble',
  logo_url TEXT,
  invoice_header TEXT DEFAULT '',
  invoice_footer TEXT DEFAULT 'شكراً لتعاملكم معنا',
  invoice_template_id SMALLINT NOT NULL DEFAULT 1 CHECK (invoice_template_id BETWEEN 1 AND 5),
  master_device_serial TEXT NOT NULL UNIQUE,
  license_key_encrypted BYTEA,
  license_status TEXT NOT NULL DEFAULT 'trial' CHECK (license_status IN ('trial', 'active', 'expired', 'suspended')),
  trial_started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  license_expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
  max_devices SMALLINT NOT NULL DEFAULT 10 CHECK (max_devices BETWEEN 1 AND 10),
  usd_exchange_rate NUMERIC(12, 4) NOT NULL DEFAULT 50.0000,
  backup_encryption_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 3. Linked Devices & Employee RBAC (Up to 10 Devices per Tenant)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.tenant_devices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  device_serial TEXT NOT NULL,
  device_label TEXT NOT NULL,
  platform TEXT NOT NULL CHECK (platform IN ('windows', 'android', 'ios_web')),
  employee_name TEXT NOT NULL,
  auth_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  role TEXT NOT NULL DEFAULT 'employee' CHECK (role IN ('owner', 'manager', 'accountant', 'sales', 'warehouse', 'employee')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  permissions JSONB NOT NULL DEFAULT '{
    "dashboard": {"view": true, "edit": false, "delete": false},
    "invoices": {"view": true, "edit": true, "delete": false},
    "items": {"view": true, "edit": false, "delete": false},
    "customers": {"view": true, "edit": true, "delete": false},
    "suppliers": {"view": false, "edit": false, "delete": false},
    "delivery": {"view": true, "edit": true, "delete": false},
    "expenses": {"view": false, "edit": false, "delete": false},
    "hr_payroll": {"view": false, "edit": false, "delete": false},
    "reports": {"view": false, "edit": false, "delete": false},
    "settings": {"view": false, "edit": false, "delete": false},
    "fields": {
      "can_view_cost_price": false,
      "can_view_sell_price": true,
      "can_view_profit": false,
      "can_view_supplier_name": false
    }
  }'::jsonb,
  last_seen_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, device_serial)
);

-- Trigger: Strictly enforce max 10 active linked devices per tenant
CREATE OR REPLACE FUNCTION public.enforce_max_devices_limit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_max_devices SMALLINT;
  v_current_count INTEGER;
BEGIN
  SELECT max_devices INTO v_max_devices FROM public.tenants WHERE id = NEW.tenant_id;
  SELECT COUNT(*) INTO v_current_count
  FROM public.tenant_devices
  WHERE tenant_id = NEW.tenant_id
    AND is_active = TRUE
    AND id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid);

  IF NEW.is_active = TRUE AND v_current_count >= COALESCE(v_max_devices, 10) THEN
    RAISE EXCEPTION 'تم الوصول للحد الأقصى للأجهزة المرتبطة (% أجهزة). احذف جهازاً قديماً لإضافة جهاز جديد.', COALESCE(v_max_devices, 10);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_max_devices ON public.tenant_devices;
CREATE TRIGGER trg_enforce_max_devices
BEFORE INSERT OR UPDATE ON public.tenant_devices
FOR EACH ROW EXECUTE FUNCTION public.enforce_max_devices_limit();

-- ----------------------------------------------------------------------------
-- 4. Marble Items Catalog (Menu) & Dynamic Formulas
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.marble_formulas (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  category_key TEXT NOT NULL, -- 'blocks', 'basins', 'surfaces', 'kitchens'
  category_name_ar TEXT NOT NULL,
  ton_to_m3_divisor NUMERIC(10, 4) NOT NULL DEFAULT 3.0000,
  m3_to_m2_multiplier NUMERIC(10, 4) NOT NULL DEFAULT 48.0000,
  waste_percent NUMERIC(6, 2) NOT NULL DEFAULT 0.00,
  custom_expression TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, category_key)
);

CREATE TABLE IF NOT EXISTS public.items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  category_key TEXT NOT NULL DEFAULT 'blocks',
  unit_type TEXT NOT NULL DEFAULT 'm2' CHECK (unit_type IN ('m2', 'm3', 'ton', 'linear_m', 'piece')),
  cost_price NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  sell_price NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  notes TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 5. Suppliers (Local Egypt vs Foreign Import + Dynamic Categories) & Customers
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.supplier_categories (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  UNIQUE (tenant_id, name)
);

CREATE TABLE IF NOT EXISTS public.suppliers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  scope TEXT NOT NULL DEFAULT 'local' CHECK (scope IN ('local', 'foreign')), -- داخل مصر / خارج مصر
  currency TEXT NOT NULL DEFAULT 'EGP' CHECK (currency IN ('EGP', 'USD')),
  category_name TEXT NOT NULL DEFAULT 'بلوكات',
  phone TEXT,
  address TEXT,
  opening_balance NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  current_balance NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.customers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  opening_balance NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  current_balance NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  credit_limit NUMERIC(16, 2) DEFAULT 0.00,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. Invoices & Marble Calculation Lines
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.invoices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  local_uuid UUID NOT NULL, -- Idempotency key for offline-first sync
  local_temp_no TEXT,
  official_no BIGINT,
  invoice_type TEXT NOT NULL DEFAULT 'sale' CHECK (invoice_type IN ('sale', 'purchase', 'sale_return', 'purchase_return')),
  customer_id UUID REFERENCES public.customers(id) ON DELETE RESTRICT,
  supplier_id UUID REFERENCES public.suppliers(id) ON DELETE RESTRICT, -- Internal only, NEVER printed on customer invoice
  usd_rate_used NUMERIC(12, 4) NOT NULL DEFAULT 50.0000,
  subtotal NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  discount NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  total_amount NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  total_cost NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  net_profit NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  paid_amount NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  remaining_amount NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  delivery_status TEXT NOT NULL DEFAULT 'pending' CHECK (delivery_status IN ('pending', 'in_progress', 'partial', 'delivered')),
  status TEXT NOT NULL DEFAULT 'confirmed' CHECK (status IN ('confirmed', 'cancelled')),
  created_by_device_id UUID REFERENCES public.tenant_devices(id) ON DELETE SET NULL,
  notes TEXT,
  issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, local_uuid)
);

CREATE TABLE IF NOT EXISTS public.invoice_lines (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  invoice_id UUID NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
  item_id UUID REFERENCES public.items(id) ON DELETE SET NULL,
  category_key TEXT NOT NULL DEFAULT 'blocks', -- blocks, basins, surfaces, kitchens
  description TEXT NOT NULL,
  -- Blocks 5 Inputs
  weight_tons NUMERIC(12, 4) DEFAULT 0,
  ton_price_usd NUMERIC(12, 4) DEFAULT 0,
  transport_clearance_egp NUMERIC(14, 2) DEFAULT 0,
  other_expenses_egp NUMERIC(14, 2) DEFAULT 0,
  sell_price_per_m2 NUMERIC(14, 2) DEFAULT 0,
  -- Calculated Marble Outputs
  calc_net_egypt_egp NUMERIC(16, 2) DEFAULT 0,
  calc_m3 NUMERIC(12, 4) DEFAULT 0,
  calc_m2 NUMERIC(12, 4) DEFAULT 0,
  total_cost_egp NUMERIC(16, 2) DEFAULT 0,
  net_sales_egp NUMERIC(16, 2) DEFAULT 0,
  net_profit_egp NUMERIC(16, 2) DEFAULT 0,
  delivered_qty NUMERIC(12, 4) DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 7. Account Ledger (Current Accounts for Customers & Suppliers)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.account_ledger (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  local_uuid UUID NOT NULL,
  party_type TEXT NOT NULL CHECK (party_type IN ('customer', 'supplier')),
  party_id UUID NOT NULL,
  entry_type TEXT NOT NULL CHECK (entry_type IN ('invoice', 'payment', 'receipt', 'return', 'adjustment', 'opening')),
  currency TEXT NOT NULL DEFAULT 'EGP' CHECK (currency IN ('EGP', 'USD')),
  exchange_rate NUMERIC(12, 4) NOT NULL DEFAULT 1.0000,
  debit NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  credit NUMERIC(16, 2) NOT NULL DEFAULT 0.00,
  invoice_id UUID REFERENCES public.invoices(id) ON DELETE SET NULL,
  description TEXT,
  created_by_device_id UUID REFERENCES public.tenant_devices(id) ON DELETE SET NULL,
  entry_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, local_uuid)
);

-- ----------------------------------------------------------------------------
-- 8. Delivery & Custody Tracking (تسليم وتسلّم)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.delivery_custody_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  local_uuid UUID NOT NULL,
  tracking_type TEXT NOT NULL CHECK (tracking_type IN ('customer_delivery', 'supplier_receive', 'cash_custody')),
  invoice_id UUID REFERENCES public.invoices(id) ON DELETE SET NULL,
  party_name TEXT NOT NULL,
  delivered_qty NUMERIC(12, 4) DEFAULT 0,
  unit_label TEXT DEFAULT 'م²',
  cash_amount NUMERIC(16, 2) DEFAULT 0,
  handed_over_by TEXT NOT NULL,
  received_by TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'completed' CHECK (status IN ('pending', 'partial', 'completed')),
  notes TEXT,
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, local_uuid)
);

-- ----------------------------------------------------------------------------
-- 9. General Expenses & Separated HR / Payroll
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.expense_categories (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  UNIQUE (tenant_id, name)
);

CREATE TABLE IF NOT EXISTS public.expenses (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  local_uuid UUID NOT NULL,
  category_name TEXT NOT NULL,
  amount NUMERIC(16, 2) NOT NULL CHECK (amount >= 0),
  notes TEXT,
  created_by_device_id UUID REFERENCES public.tenant_devices(id) ON DELETE SET NULL,
  spent_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, local_uuid)
);

CREATE TABLE IF NOT EXISTS public.employees_hr (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  job_title TEXT NOT NULL,
  phone TEXT,
  base_salary NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  hired_at DATE DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.payroll_records (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  local_uuid UUID NOT NULL,
  employee_id UUID NOT NULL REFERENCES public.employees_hr(id) ON DELETE CASCADE,
  period_month TEXT NOT NULL, -- YYYY-MM
  base_salary NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  advances NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  deductions NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  bonuses NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  net_paid NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  paid_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, local_uuid)
);

-- ----------------------------------------------------------------------------
-- 10. Differential App Releases, Encrypted Backups & Immutable Audit Logs
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.app_releases (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  platform TEXT NOT NULL CHECK (platform IN ('windows', 'android', 'web')),
  version_name TEXT NOT NULL,
  version_code INTEGER NOT NULL,
  download_url TEXT NOT NULL,
  release_notes_ar TEXT,
  sha256_checksum TEXT,
  is_mandatory BOOLEAN NOT NULL DEFAULT FALSE,
  published_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.encrypted_backups_meta (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  is_encrypted BOOLEAN NOT NULL DEFAULT TRUE,
  sha256_checksum TEXT NOT NULL,
  size_bytes BIGINT NOT NULL DEFAULT 0,
  created_by_device_id UUID REFERENCES public.tenant_devices(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  device_id UUID REFERENCES public.tenant_devices(id) ON DELETE SET NULL,
  actor_name TEXT NOT NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  before_data JSONB,
  after_data JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Prevent UPDATE or DELETE on audit_logs (Financial Tamper Protection)
CREATE OR REPLACE FUNCTION public.prevent_audit_log_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'سجل التدقيق المالي محمي ولا يمكن تعديله أو حذفه.';
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_immutable ON public.audit_logs;
CREATE TRIGGER trg_audit_immutable
BEFORE UPDATE OR DELETE ON public.audit_logs
FOR EACH ROW EXECUTE FUNCTION public.prevent_audit_log_mutation();

-- Indexes for fast long-term queries
CREATE INDEX IF NOT EXISTS idx_invoices_tenant_date ON public.invoices(tenant_id, issued_at DESC);
CREATE INDEX IF NOT EXISTS idx_ledger_tenant_party ON public.account_ledger(tenant_id, party_type, party_id, entry_date DESC);
CREATE INDEX IF NOT EXISTS idx_devices_tenant_serial ON public.tenant_devices(tenant_id, device_serial);
CREATE INDEX IF NOT EXISTS idx_audit_tenant_date ON public.audit_logs(tenant_id, created_at DESC);
