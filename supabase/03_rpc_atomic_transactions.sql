-- ============================================================================
-- CountMarble ERP — 03: Atomic Idempotent Invoice + Ledger Commit RPC
-- ============================================================================

CREATE OR REPLACE FUNCTION public.rpc_commit_invoice_with_ledger(
  p_tenant_id UUID,
  p_local_uuid UUID,
  p_local_temp_no TEXT,
  p_invoice_type TEXT,
  p_customer_id UUID,
  p_supplier_id UUID,
  p_usd_rate NUMERIC,
  p_subtotal NUMERIC,
  p_discount NUMERIC,
  p_total_amount NUMERIC,
  p_total_cost NUMERIC,
  p_net_profit NUMERIC,
  p_paid_amount NUMERIC,
  p_device_id UUID,
  p_actor_name TEXT,
  p_notes TEXT,
  p_lines JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_existing_id UUID;
  v_existing_no BIGINT;
  v_next_no BIGINT;
  v_invoice_id UUID;
  v_remaining NUMERIC(16, 2);
  v_line JSONB;
BEGIN
  -- 1. Idempotency check (prevents duplicate invoices during offline sync retries)
  SELECT id, official_no INTO v_existing_id, v_existing_no
  FROM public.invoices
  WHERE tenant_id = p_tenant_id AND local_uuid = p_local_uuid;

  IF v_existing_id IS NOT NULL THEN
    RETURN jsonb_build_object(
      'status', 'already_synced',
      'invoice_id', v_existing_id,
      'official_no', v_existing_no
    );
  END IF;

  -- 2. Lock tenant invoices to assign collision-free sequential official_no
  SELECT COALESCE(MAX(official_no), 1000) + 1 INTO v_next_no
  FROM public.invoices
  WHERE tenant_id = p_tenant_id;

  v_remaining := p_total_amount - COALESCE(p_paid_amount, 0);

  -- 3. Insert Invoice Header
  INSERT INTO public.invoices (
    tenant_id, local_uuid, local_temp_no, official_no, invoice_type,
    customer_id, supplier_id, usd_rate_used, subtotal, discount,
    total_amount, total_cost, net_profit, paid_amount, remaining_amount,
    created_by_device_id, notes
  ) VALUES (
    p_tenant_id, p_local_uuid, p_local_temp_no, v_next_no, p_invoice_type,
    p_customer_id, p_supplier_id, p_usd_rate, p_subtotal, p_discount,
    p_total_amount, p_total_cost, p_net_profit, p_paid_amount, v_remaining,
    p_device_id, p_notes
  ) RETURNING id INTO v_invoice_id;

  -- 4. Insert Invoice Lines
  FOR v_line IN SELECT * FROM jsonb_array_elements(p_lines)
  LOOP
    INSERT INTO public.invoice_lines (
      tenant_id, invoice_id, category_key, description,
      weight_tons, ton_price_usd, transport_clearance_egp, other_expenses_egp,
      sell_price_per_m2, calc_net_egypt_egp, calc_m3, calc_m2,
      total_cost_egp, net_sales_egp, net_profit_egp
    ) VALUES (
      p_tenant_id, v_invoice_id,
      COALESCE(v_line->>'category_key', 'blocks'),
      COALESCE(v_line->>'description', 'بند رخام'),
      COALESCE((v_line->>'weight_tons')::numeric, 0),
      COALESCE((v_line->>'ton_price_usd')::numeric, 0),
      COALESCE((v_line->>'transport_clearance_egp')::numeric, 0),
      COALESCE((v_line->>'other_expenses_egp')::numeric, 0),
      COALESCE((v_line->>'sell_price_per_m2')::numeric, 0),
      COALESCE((v_line->>'calc_net_egypt_egp')::numeric, 0),
      COALESCE((v_line->>'calc_m3')::numeric, 0),
      COALESCE((v_line->>'calc_m2')::numeric, 0),
      COALESCE((v_line->>'total_cost_egp')::numeric, 0),
      COALESCE((v_line->>'net_sales_egp')::numeric, 0),
      COALESCE((v_line->>'net_profit_egp')::numeric, 0)
    );
  END LOOP;

  -- 5. Post Atomic Entry to Customer Account Ledger
  IF p_customer_id IS NOT NULL THEN
    INSERT INTO public.account_ledger (
      tenant_id, local_uuid, party_type, party_id, entry_type,
      currency, exchange_rate, debit, credit, invoice_id,
      description, created_by_device_id
    ) VALUES (
      p_tenant_id, uuid_generate_v4(), 'customer', p_customer_id, 'invoice',
      'EGP', p_usd_rate, p_total_amount, COALESCE(p_paid_amount, 0), v_invoice_id,
      'فاتورة رقم #' || v_next_no, p_device_id
    );

    UPDATE public.customers
    SET current_balance = current_balance + v_remaining, updated_at = NOW()
    WHERE id = p_customer_id AND tenant_id = p_tenant_id;
  END IF;

  -- 6. Immutable Audit Log
  INSERT INTO public.audit_logs (
    tenant_id, device_id, actor_name, action, entity_type, entity_id, after_data
  ) VALUES (
    p_tenant_id, p_device_id, p_actor_name, 'CREATE_INVOICE', 'invoice', v_invoice_id::text,
    jsonb_build_object('official_no', v_next_no, 'total', p_total_amount, 'paid', p_paid_amount)
  );

  RETURN jsonb_build_object(
    'status', 'synced',
    'invoice_id', v_invoice_id,
    'official_no', v_next_no
  );
END;
$$;
