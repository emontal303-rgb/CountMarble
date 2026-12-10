-- ============================================================================
-- CountMarble ERP — 02: Strict Multi-Tenant Row Level Security (RLS)
-- ============================================================================

-- Helper: Resolve current user's active tenant_id from linked devices
CREATE OR REPLACE FUNCTION public.current_tenant_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT tenant_id
  FROM public.tenant_devices
  WHERE auth_user_id = auth.uid()
    AND is_active = TRUE
  LIMIT 1;
$$;

-- Helper: Check if current authenticated device has owner role
CREATE OR REPLACE FUNCTION public.is_tenant_owner()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.tenant_devices
    WHERE auth_user_id = auth.uid()
      AND is_active = TRUE
      AND role = 'owner'
  );
$$;

-- Enable RLS across all tenant tables
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marble_formulas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.supplier_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoice_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.account_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_custody_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.employees_hr ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payroll_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.encrypted_backups_meta ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;

-- Tenant policies
CREATE POLICY "tenant_read_own" ON public.tenants
  FOR SELECT USING (id = public.current_tenant_id());
CREATE POLICY "tenant_owner_update" ON public.tenants
  FOR UPDATE USING (id = public.current_tenant_id() AND public.is_tenant_owner());

-- Devices policies (only owner can add/edit/delete up to 10 linked devices)
CREATE POLICY "devices_read_tenant" ON public.tenant_devices
  FOR SELECT USING (tenant_id = public.current_tenant_id());
CREATE POLICY "devices_owner_manage" ON public.tenant_devices
  FOR ALL USING (tenant_id = public.current_tenant_id() AND public.is_tenant_owner());

-- Generic tenant isolation policies for core business tables
DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'marble_formulas', 'items', 'supplier_categories', 'suppliers', 'customers',
    'invoices', 'invoice_lines', 'account_ledger', 'delivery_custody_logs',
    'expense_categories', 'expenses', 'employees_hr', 'payroll_records',
    'encrypted_backups_meta'
  ] LOOP
    EXECUTE format('DROP POLICY IF EXISTS "tenant_iso_%s" ON public.%I;', tbl, tbl);
    EXECUTE format(
      'CREATE POLICY "tenant_iso_%s" ON public.%I FOR ALL USING (tenant_id = public.current_tenant_id()) WITH CHECK (tenant_id = public.current_tenant_id());',
      tbl, tbl
    );
  END LOOP;
END $$;

-- Audit logs: append-only per tenant
CREATE POLICY "audit_read_tenant" ON public.audit_logs
  FOR SELECT USING (tenant_id = public.current_tenant_id());
CREATE POLICY "audit_insert_tenant" ON public.audit_logs
  FOR INSERT WITH CHECK (tenant_id = public.current_tenant_id());

-- App releases: public read for update checks
CREATE POLICY "releases_read_all" ON public.app_releases
  FOR SELECT USING (TRUE);
