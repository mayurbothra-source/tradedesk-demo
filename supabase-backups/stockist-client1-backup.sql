-- ============================================================
-- Supabase Backup: stockist-client1
-- Project ID: hgezditsbazhftrgxlbp
-- Region: ap-northeast-1
-- Backup date: 2026-12-04
-- ============================================================

BEGIN;

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;

-- Tables
CREATE TABLE IF NOT EXISTS public.clients (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "name" text NOT NULL,
  "connector_key" text NOT NULL,
  "sheet_id" text,
  "sheet_range" text NOT NULL DEFAULT 'Catalog!A2:G'::text,
  "requisition_emails" text[] NOT NULL DEFAULT '{}'::text[],
  "requisition_whatsapp" text[] NOT NULL DEFAULT '{}'::text[],
  "stock_badge_enabled" boolean NOT NULL DEFAULT true,
  "sales_ledger_name" text NOT NULL DEFAULT 'Sales'::text,
  "so_mode" text NOT NULL DEFAULT 'full'::text,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "clients_connector_key_key" UNIQUE (connector_key),
  CONSTRAINT "clients_pkey" PRIMARY KEY (id),
  CONSTRAINT "clients_so_mode_check" CHECK ((so_mode = ANY (ARRAY['full'::text, 'split'::text])))
);

CREATE TABLE IF NOT EXISTS public.customers (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "client_id" uuid NOT NULL,
  "name" text NOT NULL,
  "cust_code" text NOT NULL,
  "tally_ledger_name" text,
  "active" boolean NOT NULL DEFAULT true,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "customers_client_id_cust_code_key" UNIQUE (client_id, cust_code),
  CONSTRAINT "customers_pkey" PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.app_users (
  "id" uuid NOT NULL,
  "client_id" uuid NOT NULL,
  "customer_id" uuid,
  "role" text NOT NULL,
  "view_scope" text NOT NULL DEFAULT 'own'::text,
  "full_name" text NOT NULL DEFAULT ''::text,
  "active" boolean NOT NULL DEFAULT true,
  CONSTRAINT "app_users_pkey" PRIMARY KEY (id),
  CONSTRAINT "app_users_role_check" CHECK ((role = ANY (ARRAY['customer'::text, 'staff'::text, 'admin'::text]))),
  CONSTRAINT "app_users_view_scope_check" CHECK ((view_scope = ANY (ARRAY['own'::text, 'company'::text])))
);

CREATE TABLE IF NOT EXISTS public.catalog_items (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "client_id" uuid NOT NULL,
  "part_number" text NOT NULL,
  "description" text NOT NULL DEFAULT ''::text,
  "unit" text NOT NULL DEFAULT 'pcs'::text,
  "price" numeric,
  "discount_slabs" jsonb NOT NULL DEFAULT '[]'::jsonb,
  "gst_percent" numeric,
  "active" boolean NOT NULL DEFAULT true,
  "in_tally" boolean NOT NULL DEFAULT false,
  "updated_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "catalog_items_client_id_part_number_key" UNIQUE (client_id, part_number),
  CONSTRAINT "catalog_items_pkey" PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.stock_mirror (
  "client_id" uuid NOT NULL,
  "part_number" text NOT NULL,
  "qty" numeric NOT NULL DEFAULT 0,
  "synced_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "stock_mirror_pkey" PRIMARY KEY (client_id, part_number)
);

CREATE TABLE IF NOT EXISTS public.orders (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "client_id" uuid NOT NULL,
  "customer_id" uuid NOT NULL,
  "placed_by" uuid NOT NULL,
  "order_no" text NOT NULL,
  "status" text NOT NULL DEFAULT 'pending'::text,
  "note" text NOT NULL DEFAULT ''::text,
  "amended" boolean NOT NULL DEFAULT false,
  "reject_reason" text,
  "tally_so_no" text,
  "push_error" text,
  "approved_by" uuid,
  "approved_at" timestamp with time zone,
  "pushed_at" timestamp with time zone,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "orders_order_no_key" UNIQUE (order_no),
  CONSTRAINT "orders_pkey" PRIMARY KEY (id),
  CONSTRAINT "orders_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'pushed'::text, 'push_failed'::text, 'rejected'::text, 'cancelled'::text])))
);

CREATE TABLE IF NOT EXISTS public.order_lines (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "order_id" uuid NOT NULL,
  "part_number" text NOT NULL,
  "description" text NOT NULL DEFAULT ''::text,
  "unit" text NOT NULL DEFAULT 'pcs'::text,
  "qty" numeric NOT NULL,
  "so_qty" numeric NOT NULL DEFAULT 0,
  "req_qty" numeric NOT NULL DEFAULT 0,
  "unit_price" numeric,
  "price_source" text NOT NULL DEFAULT 'sheet'::text,
  CONSTRAINT "order_lines_order_id_part_number_key" UNIQUE (order_id, part_number),
  CONSTRAINT "order_lines_pkey" PRIMARY KEY (id),
  CONSTRAINT "order_lines_price_source_check" CHECK ((price_source = ANY (ARRAY['sheet'::text, 'staff'::text]))),
  CONSTRAINT "order_lines_qty_check" CHECK ((qty > (0)::numeric))
);

CREATE TABLE IF NOT EXISTS public.requisitions (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "client_id" uuid NOT NULL,
  "order_id" uuid NOT NULL,
  "order_no" text NOT NULL,
  "customer_name" text NOT NULL,
  "lines" jsonb NOT NULL,
  "emailed_at" timestamp with time zone,
  "email_error" text,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "requisitions_pkey" PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.alerts (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "client_id" uuid NOT NULL,
  "kind" text NOT NULL,
  "message" text NOT NULL,
  "data" jsonb NOT NULL DEFAULT '{}'::jsonb,
  "resolved" boolean NOT NULL DEFAULT false,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "alerts_pkey" PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.audit_log (
  "id" bigint NOT NULL,
  "client_id" uuid NOT NULL,
  "order_id" uuid,
  "actor" uuid,
  "action" text NOT NULL,
  "detail" jsonb NOT NULL DEFAULT '{}'::jsonb,
  "at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "audit_log_pkey" PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.connector_status (
  "client_id" uuid NOT NULL,
  "last_seen" timestamp with time zone NOT NULL DEFAULT now(),
  "last_stock_sync" timestamp with time zone,
  "tally_version" text,
  CONSTRAINT "connector_status_pkey" PRIMARY KEY (client_id)
);

-- Foreign keys
ALTER TABLE public.customers ADD CONSTRAINT "customers_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.app_users ADD CONSTRAINT "app_users_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.app_users ADD CONSTRAINT "app_users_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE;
-- Skipped (auth schema): ALTER TABLE public.app_users ADD CONSTRAINT "app_users_id_fkey" FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.catalog_items ADD CONSTRAINT "catalog_items_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.stock_mirror ADD CONSTRAINT "stock_mirror_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.orders ADD CONSTRAINT "orders_approved_by_fkey" FOREIGN KEY (approved_by) REFERENCES app_users(id);
ALTER TABLE public.orders ADD CONSTRAINT "orders_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.orders ADD CONSTRAINT "orders_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES customers(id);
ALTER TABLE public.orders ADD CONSTRAINT "orders_placed_by_fkey" FOREIGN KEY (placed_by) REFERENCES app_users(id);
ALTER TABLE public.order_lines ADD CONSTRAINT "order_lines_order_id_fkey" FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;
ALTER TABLE public.requisitions ADD CONSTRAINT "requisitions_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.requisitions ADD CONSTRAINT "requisitions_order_id_fkey" FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;
ALTER TABLE public.alerts ADD CONSTRAINT "alerts_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;
ALTER TABLE public.connector_status ADD CONSTRAINT "connector_status_client_id_fkey" FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE;

-- Indexes
CREATE INDEX idx_catalog_client_active ON public.catalog_items USING btree (client_id, active) WHERE (active = true);
CREATE INDEX idx_catalog_partno ON public.catalog_items USING btree (client_id, lower(part_number) text_pattern_ops);
CREATE INDEX idx_catalog_desc ON public.catalog_items USING btree (client_id, lower(description) text_pattern_ops);
CREATE INDEX idx_orders_client_status ON public.orders USING btree (client_id, status, created_at DESC);
CREATE INDEX idx_orders_customer ON public.orders USING btree (customer_id, created_at DESC);
CREATE INDEX idx_order_lines_order ON public.order_lines USING btree (order_id);
CREATE INDEX idx_requisitions_client ON public.requisitions USING btree (client_id, created_at DESC);
CREATE INDEX idx_alerts_client_unresolved ON public.alerts USING btree (client_id, resolved) WHERE (resolved = false);
CREATE INDEX idx_audit_order ON public.audit_log USING btree (order_id, at DESC);

-- Data
-- clients: 1 rows
INSERT INTO public.clients ("id", "name", "connector_key", "sheet_id", "sheet_range", "requisition_emails", "requisition_whatsapp", "stock_badge_enabled", "sales_ledger_name", "so_mode", "created_at") VALUES ('83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'Test Distributor', 'test-connector-key-12345', '1bnoGSCxUrWMsD6b5enrAPC4zrRDke7HIUwV4jSSYtLs', 'Catalog!A2:G', '["your@email.com"]'::jsonb, '["919830000000"]'::jsonb, true, 'Sales', 'full', '2026-07-28T09:15:56.460978+00:00');

-- customers: 1 rows
INSERT INTO public.customers ("id", "client_id", "name", "cust_code", "tally_ledger_name", "active", "created_at") VALUES ('3a7cf196-893e-4e90-a049-731238096798', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'Test Customer Co', 'TEST', 'Test Customer Co', true, '2026-07-28T09:15:56.460978+00:00');

-- app_users: 2 rows
INSERT INTO public.app_users ("id", "client_id", "customer_id", "role", "view_scope", "full_name", "active") VALUES ('8c86e60a-47bb-4efb-8723-086b0b2c1db6', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '3a7cf196-893e-4e90-a049-731238096798', 'customer', 'company', 'Test Customer', true);
INSERT INTO public.app_users ("id", "client_id", "customer_id", "role", "view_scope", "full_name", "active") VALUES ('7d0f9299-f42e-4b71-9b99-37e0a77c8db0', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', NULL, 'staff', 'own', 'Test Staff', true);

-- catalog_items: 88 rows
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('a8f3d22c-8e14-4de3-870f-66fcb31a55d3', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '103-137', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('19450d71-f35e-4b55-9623-02cfad45dd92', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '103-138', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('0c14526d-7bc1-44e1-aa65-618936faaaf1', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '103-139', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('6bd4647a-4264-4318-b453-b4e3b51b504a', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '103-140', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('5d3ad33a-9a6f-466a-a1e9-1e0535d2473f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '1044A', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('81211dd6-9773-46e3-9cd0-e04013c31304', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '187-901-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f9ea85e2-52d2-4307-b3a4-cc7f5766a6f6', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-130', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('e63d9225-b85f-4b44-a2d4-8b46b360766a', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-131', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('697c25f0-81b4-4b06-bdac-7f2b6b7f5048', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-132', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('dd1a40d6-2fc9-46ed-a808-b191bbfff1d7', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-133', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('17fdd02a-8e28-43c4-9df8-be3a333c2d9c', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-613-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('50cbf742-3b79-4ddf-8351-f2d2c296a71b', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-614-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('379b760f-ea57-498b-9624-9e041b3982f5', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-615-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d9020093-9cbb-437e-b79a-f81e552330ab', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-630-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('1c8c4cfd-2472-407d-8617-c635f2ef8417', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-631-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('5b946875-2ac0-40d6-8ee5-7731a1a009e2', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-632-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('695b6a53-de6f-4835-87b1-a6f85d529b82', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '192-633-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f969e23a-72aa-4321-85f5-c6f34c8debe5', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '2046A', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('8ceb934f-997a-4d73-bf7f-ed3e98142a40', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '2109A-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('c98e563b-53ba-4919-8970-583bf29525d2', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '264-505', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('0732d8c2-0994-4423-8597-1a737ccabcc0', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-230-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('bf42a350-44e8-4f4a-9d4f-817c032bf59f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-231-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('a0a73567-51f4-4793-8e88-962394f9aeae', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-232-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('163d39d5-c638-4bdc-972a-9381a49668fb', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-233-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('35b9f5cc-757c-4b53-b811-446580dcbd61', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-240-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('53886772-5804-45f1-b79e-9888d078b9bd', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-241-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('22b9ba35-c74b-46dd-b7f5-16a213feb52c', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-242-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('e65d4516-d562-49e0-8ac3-839968dcfe51', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-243-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('c515aecd-b2e9-406b-a626-6addd948b50d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-340-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('e4cebf73-6524-4b30-8d04-8a06eb15f818', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-821-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('4d42e486-cbdc-4801-a7da-8ab795c2156b', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '293-831-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('7ae5a4b3-30aa-4f0e-80dc-d8df8f3276b2', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '3058A-19', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('519941cd-3a2e-4703-b462-2319b8f366ac', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '500-173-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('110c27ed-c455-4317-aeba-60c0c60a81d5', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '500-196-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d341f142-0a64-415c-a51f-b150832e9048', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '500-197-30', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('e0b15cd6-e2f0-413d-bddc-83cedb42b29c', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '500-754-20', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('b02919f7-e84d-4abc-9d57-dad8f272faed', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '500-764-20', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('ab9bad74-f9a7-460f-821b-a5a8c92e4934', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '505-730', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('5171d497-b425-47ad-a9fd-b6469e832508', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '505-731', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('e0506948-db67-483d-b841-465a2ee745c4', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '505-732', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('80fab035-1b8a-45ef-83bc-ad6999a3e6bb', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '505-733', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('cd98008e-3870-4afe-a60d-9f22bce0f7a0', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '505-745', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('ead8c808-04f1-4c7b-9a87-55f0c56f5712', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-201', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('8a962613-465d-4fe0-9340-caabca79883f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-209', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('5a4b9908-0e18-4e17-a53b-55754d073dec', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-701', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f84f0ac5-9a83-40c8-9da3-25cbb56d273d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-702', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('5acb2884-fd5d-4d15-b92f-dc71adeb31ea', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-703', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('6dfbdaf3-7913-4f7e-9a4d-063c410afa77', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '511-705', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('bdee4f3b-af88-41a0-aebf-d862bdf41163', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '513-404-10A', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f32a0965-515f-46e0-8371-00aef394ef12', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '513-405-10A', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('addcf883-abcd-4aea-bc52-0173d5c93a33', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '513-517-10T', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('9088bf19-51f3-4723-ba31-5fbffe39213d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-102', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('cfaee86b-181b-40cf-9d68-f1dcb5e33cc0', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-103', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d8c12b32-8205-4df2-9db7-879627c0776e', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-104', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('06a9a940-1f79-41b8-bedb-b24e2cf0eace', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-105', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('b2b0a290-47bf-4fb7-8cb0-fc6ef8ae5417', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-106', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('7325a047-023f-4d82-85e1-f8e2124ffd7f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-107', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('1168b6e7-d7c3-45fa-b325-03a9ffd70e1f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-108', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('9b121739-e12b-4e04-8c48-819635e3b5c5', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '514-109', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('b7092b27-41ce-4054-bc41-e144d8d94001', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-938-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d8f93382-f454-4321-83ca-ec1e247417b8', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-939-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('91be2aef-4d48-4967-a1c9-7a5f21270de6', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-946-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('357500e5-b5e0-4e33-90db-0b33d71b96b9', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-947-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('7ad4ecc1-3efd-41b9-93f4-3f76a5984a78', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-966-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('a31f3581-9046-4430-ae4a-52e9efa704cc', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '516-967-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('9a9bd26b-f6a3-4725-b60a-a747d1a70334', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '530-118', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('9256303f-1cb0-4146-9b21-25dec89cc95a', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '530-119', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('7b3bf063-23dc-4adb-867e-8a3597afd995', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '530-312', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('2a8b9263-86a4-438c-a4ba-be044c1f2c7d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '532-119', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('abebb2cb-1cbf-403a-8b8e-8c926896cff8', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '532-120', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('6ebe4c42-3f19-4a72-90fe-63571ed84265', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '532-121', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d2dd19cd-363c-4cda-8be3-ce7f3b3d98a5', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '543-553E', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('3e14500b-0104-418e-b343-231b961321d8', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '543-700', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('99cd02b9-a1d5-48a5-a6bb-23c87f859acb', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '543-781-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('ad128a06-1077-4f0d-a8d7-539fec79e4a1', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '543-851E', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('922d81cc-790d-46bd-a74c-0c9d760b3d20', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '543-853E', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('a5e5224c-8f14-4c6f-92e1-7e07f49d2f3a', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '570-402', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('2f98d26b-fd67-4f74-afe0-3b19530e4d5d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '570-404', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('0406cdd3-680a-42bd-b298-66972b41f501', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '570-412', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f2c89750-140c-487a-85df-aeef92cf65e6', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '570-413', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('fce265ee-c5c2-499c-a064-e4dbd2e137d0', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '570-414', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('d505a7bb-e1a5-4888-9ce4-62c82494dd53', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '7010S-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('f9cbab83-c5c5-4ee3-a147-524fdb546481', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '7011S-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('b78da451-7888-487c-9d4c-93a2ea55018f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '7012-10', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('911897c3-064d-4b53-9f46-a96ea6399ab6', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '7301A', '', 'pcs', NULL, '[]'::jsonb, NULL, true, false, '2026-07-28T13:37:47.46+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('eb7f9b3a-3e5f-4602-8423-bfa302cdb0cc', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'ABC-1001', 'Ball Bearing 6204', 'pcs', 145, '[{"min": 50, "price": 138}]'::jsonb, NULL, false, false, '2026-07-28T09:15:56.460978+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('a2a17672-f042-460f-8579-e0a5e680979e', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'ABC-1002', 'Oil Seal 35x52', 'pcs', 95, '[]'::jsonb, NULL, false, false, '2026-07-28T09:15:56.460978+00:00');
INSERT INTO public.catalog_items ("id", "client_id", "part_number", "description", "unit", "price", "discount_slabs", "gst_percent", "active", "in_tally", "updated_at") VALUES ('594e77b9-9a31-448c-ad12-fd2c6f224006', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'XYZ-2210', 'V-Belt A42', 'pcs', NULL, '[]'::jsonb, NULL, false, false, '2026-07-28T09:15:56.460978+00:00');

-- stock_mirror: 2 rows
INSERT INTO public.stock_mirror ("client_id", "part_number", "qty", "synced_at") VALUES ('83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'ABC-1001', 40, '2026-07-28T09:15:56.460978+00:00');
INSERT INTO public.stock_mirror ("client_id", "part_number", "qty", "synced_at") VALUES ('83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'ABC-1002', 0, '2026-07-28T09:15:56.460978+00:00');

-- orders: 3 rows
INSERT INTO public.orders ("id", "client_id", "customer_id", "placed_by", "order_no", "status", "note", "amended", "reject_reason", "tally_so_no", "push_error", "approved_by", "approved_at", "pushed_at", "created_at") VALUES ('791e845b-228c-4730-ba28-4e6731197f1f', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '3a7cf196-893e-4e90-a049-731238096798', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'TEST-280726-01', 'pending', '', false, NULL, NULL, NULL, NULL, NULL, NULL, '2026-07-28T13:41:05.266419+00:00');
INSERT INTO public.orders ("id", "client_id", "customer_id", "placed_by", "order_no", "status", "note", "amended", "reject_reason", "tally_so_no", "push_error", "approved_by", "approved_at", "pushed_at", "created_at") VALUES ('30bcac31-861d-4126-a0ca-5764b3b5e14d', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '3a7cf196-893e-4e90-a049-731238096798', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'TEST-280726-02', 'pending', '', false, NULL, NULL, NULL, NULL, NULL, NULL, '2026-07-28T13:50:34.071438+00:00');
INSERT INTO public.orders ("id", "client_id", "customer_id", "placed_by", "order_no", "status", "note", "amended", "reject_reason", "tally_so_no", "push_error", "approved_by", "approved_at", "pushed_at", "created_at") VALUES ('16cf605a-8a38-4f22-afa0-51291ffee985', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '3a7cf196-893e-4e90-a049-731238096798', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'TEST-010826-01', 'pending', '', false, NULL, NULL, NULL, NULL, NULL, NULL, '2026-08-01T02:48:01.902328+00:00');

-- order_lines: 6 rows
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('25409bcc-d626-44c1-a4e4-a99c75368d91', '791e845b-228c-4730-ba28-4e6731197f1f', '103-137', '', 'pcs', 1, 0, 0, NULL, 'sheet');
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('51ce2bb3-0090-4606-9bf4-003a0a856367', '791e845b-228c-4730-ba28-4e6731197f1f', '192-133', '', 'pcs', 5, 0, 0, NULL, 'sheet');
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('10321d3d-c9cd-4390-9fe8-95e823f0cfb0', '791e845b-228c-4730-ba28-4e6731197f1f', '103-140', '', 'pcs', 1, 0, 0, NULL, 'sheet');
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('87ad5ee9-b537-4ee3-b425-73f0ac71346f', '30bcac31-861d-4126-a0ca-5764b3b5e14d', '103-140', '', 'pcs', 1, 0, 0, NULL, 'sheet');
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('6db62028-8c0a-4519-a22c-1388164225a1', '30bcac31-861d-4126-a0ca-5764b3b5e14d', '192-131', '', 'pcs', 1, 0, 0, NULL, 'sheet');
INSERT INTO public.order_lines ("id", "order_id", "part_number", "description", "unit", "qty", "so_qty", "req_qty", "unit_price", "price_source") VALUES ('6748f313-e616-4231-aa52-17ce26df9a43', '16cf605a-8a38-4f22-afa0-51291ffee985', '192-130', '', 'pcs', 12, 0, 0, NULL, 'sheet');

-- alerts: 1 rows
INSERT INTO public.alerts ("id", "client_id", "kind", "message", "data", "resolved", "created_at") VALUES ('b7b89b49-5767-43f1-b650-0123aed981ac', '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', 'sheet_error', 'The Google Sheet has 2 row(s) with problems. Those rows were skipped:
Row 2: discount slabs — bad slab "18%"
Row 3: discount slabs — bad slab "18%"', '{}'::jsonb, false, '2026-07-28T13:37:48.704+00:00');

-- audit_log: 3 rows
INSERT INTO public.audit_log ("id", "client_id", "order_id", "actor", "action", "detail", "at") VALUES (1, '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '791e845b-228c-4730-ba28-4e6731197f1f', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'placed', '{"order_no": "TEST-280726-01"}'::jsonb, '2026-07-28T13:41:05.266419+00:00');
INSERT INTO public.audit_log ("id", "client_id", "order_id", "actor", "action", "detail", "at") VALUES (2, '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '30bcac31-861d-4126-a0ca-5764b3b5e14d', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'placed', '{"order_no": "TEST-280726-02"}'::jsonb, '2026-07-28T13:50:34.071438+00:00');
INSERT INTO public.audit_log ("id", "client_id", "order_id", "actor", "action", "detail", "at") VALUES (3, '83b78f56-4c1a-43f3-b674-2e8ecb9aee08', '16cf605a-8a38-4f22-afa0-51291ffee985', '8c86e60a-47bb-4efb-8723-086b0b2c1db6', 'placed', '{"order_no": "TEST-010826-01"}'::jsonb, '2026-08-01T02:48:01.902328+00:00');

-- Row Level Security
ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catalog_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_mirror ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.requisitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.connector_status ENABLE ROW LEVEL SECURITY;

-- Policies
CREATE POLICY "client read staff" ON public.clients
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING ((((me()).client_id = id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "customers read staff" ON public.customers
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "own customer read" ON public.customers
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING ((id = (me()).customer_id));

CREATE POLICY "own profile" ON public.app_users
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING ((id = auth.uid()));

CREATE POLICY "catalog read" ON public.catalog_items
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND active));

CREATE POLICY "stock staff only" ON public.stock_mirror
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "orders customer read" ON public.orders
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((customer_id = (me()).customer_id) AND (((me()).view_scope = 'company'::text) OR (placed_by = auth.uid()))));

CREATE POLICY "orders staff read" ON public.orders
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "lines read" ON public.order_lines
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING ((EXISTS ( SELECT 1
   FROM orders o
  WHERE ((o.id = order_lines.order_id) AND (((o.customer_id = (me()).customer_id) AND (((me()).view_scope = 'company'::text) OR (o.placed_by = auth.uid()))) OR ((o.client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))))))));

CREATE POLICY "requisitions staff" ON public.requisitions
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "alerts resolve" ON public.alerts
  AS PERMISSIVE
  FOR UPDATE
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "alerts staff" ON public.alerts
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "audit staff" ON public.audit_log
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

CREATE POLICY "connector status staff" ON public.connector_status
  AS PERMISSIVE
  FOR SELECT
  TO public
  USING (((client_id = (me()).client_id) AND ((me()).role = ANY (ARRAY['staff'::text, 'admin'::text]))));

-- Functions
CREATE OR REPLACE FUNCTION public.retry_push(p_order uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare u app_users;
begin
  u := me();
  if u is null or u.role not in ('staff','admin') then raise exception 'Staff only.'; end if;
  update orders set status = 'approved', push_error = null
  where id = p_order and client_id = u.client_id and status = 'push_failed';
  insert into audit_log (client_id, order_id, actor, action) values (u.client_id, p_order, u.id, 'retry_push');
end $function$


CREATE OR REPLACE FUNCTION public.get_my_client_info()
 RETURNS TABLE(name text, stock_badge_enabled boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select c.name, c.stock_badge_enabled
  from clients c
  where c.id = (select client_id from app_users where id = auth.uid() and active)
$function$


CREATE OR REPLACE FUNCTION public.me()
 RETURNS app_users
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select * from app_users where id = auth.uid() and active
$function$


CREATE OR REPLACE FUNCTION public.slab_price(p_price numeric, p_slabs jsonb, p_qty numeric)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select coalesce(
    (select (s->>'price')::numeric from jsonb_array_elements(coalesce(p_slabs,'[]'::jsonb)) s
      where (s->>'min')::numeric <= p_qty
      order by (s->>'min')::numeric desc limit 1),
    p_price)
$function$


CREATE OR REPLACE FUNCTION public.next_order_no(p_customer uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_code text; v_n int; v_no text;
begin
  select cust_code into v_code from customers where id = p_customer;
  perform pg_advisory_xact_lock(hashtext(p_customer::text || to_char(now(),'DDMMYY')));
  select count(*) + 1 into v_n from orders
    where customer_id = p_customer and created_at::date = current_date;
  v_no := v_code || '-' || to_char(now(),'DDMMYY') || '-' || lpad(v_n::text, 2, '0');
  return v_no;
end $function$


CREATE OR REPLACE FUNCTION public.place_order(p_items jsonb, p_note text DEFAULT ''::text)
 RETURNS orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  u app_users; v_order orders; it jsonb; c catalog_items;
begin
  u := me();
  if u is null or u.role <> 'customer' or u.customer_id is null then
    raise exception 'Only customer logins can place orders.';
  end if;
  if jsonb_array_length(coalesce(p_items,'[]'::jsonb)) = 0 then
    raise exception 'The order has no items.';
  end if;

  insert into orders (client_id, customer_id, placed_by, order_no, note)
  values (u.client_id, u.customer_id, u.id, next_order_no(u.customer_id), coalesce(p_note,''))
  returning * into v_order;

  for it in select * from jsonb_array_elements(p_items) loop
    select * into c from catalog_items
      where client_id = u.client_id and part_number = (it->>'part_number') and active;
    if c is null then
      raise exception 'Part number % is not in the system.', it->>'part_number';
    end if;
    if (it->>'qty')::numeric <= 0 then
      raise exception 'Quantity for % must be more than 0.', c.part_number;
    end if;
    insert into order_lines (order_id, part_number, description, unit, qty, unit_price, price_source)
    values (v_order.id, c.part_number, c.description, c.unit, (it->>'qty')::numeric,
            slab_price(c.price, c.discount_slabs, (it->>'qty')::numeric), 'sheet');
  end loop;

  insert into audit_log (client_id, order_id, actor, action, detail)
  values (u.client_id, v_order.id, u.id, 'placed', jsonb_build_object('order_no', v_order.order_no));
  return v_order;
end $function$


CREATE OR REPLACE FUNCTION public.cancel_order(p_order uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare u app_users; o orders;
begin
  u := me();
  select * into o from orders where id = p_order;
  if o is null or u is null or u.customer_id is distinct from o.customer_id then
    raise exception 'Order not found.';
  end if;
  if o.status <> 'pending' then
    raise exception 'This order is already being processed. Please call to change it.';
  end if;
  update orders set status = 'cancelled' where id = p_order;
  insert into audit_log (client_id, order_id, actor, action) values (o.client_id, p_order, u.id, 'cancelled');
end $function$


CREATE OR REPLACE FUNCTION public.approve_order(p_order uuid, p_lines jsonb)
 RETURNS orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  u app_users; o orders; ln jsonb; l order_lines; stk numeric; cust customers;
  req jsonb := '[]'::jsonb; v_amended boolean := false; keep uuid[] := '{}';
begin
  u := me();
  if u is null or u.role not in ('staff','admin') then
    raise exception 'Only staff can approve orders.';
  end if;
  select * into o from orders where id = p_order and client_id = u.client_id for update;
  if o is null then raise exception 'Order not found.'; end if;
  if o.status <> 'pending' then raise exception 'Only pending orders can be approved.'; end if;

  select * into cust from customers where id = o.customer_id;
  cust.tally_ledger_name := trim(cust.tally_ledger_name);
  if cust.tally_ledger_name is null or cust.tally_ledger_name = '' then
    raise exception 'This customer has no Tally ledger mapped yet. Map it first.';
  end if;
  update customers set tally_ledger_name = cust.tally_ledger_name where id = cust.id;

  for ln in select * from jsonb_array_elements(p_lines) loop
    select * into l from order_lines where id = (ln->>'id')::uuid and order_id = p_order;
    if l is null then raise exception 'Order line not found.'; end if;
    keep := keep || l.id;
    if (ln->>'unit_price') is null or (ln->>'unit_price')::numeric < 0 then
      raise exception 'Price missing or invalid for %. Enter a valid price before approving.', l.part_number;
    end if;
    if (ln->>'qty')::numeric <= 0 then
      raise exception 'Quantity for % must be more than 0.', l.part_number;
    end if;
    if (ln->>'qty')::numeric <> l.qty or (ln->>'unit_price')::numeric is distinct from l.unit_price then
      v_amended := true;
    end if;
    select coalesce(qty,0) into stk from stock_mirror
      where client_id = u.client_id and part_number = l.part_number;
    stk := coalesce(stk, 0);
    update order_lines set
      qty = (ln->>'qty')::numeric,
      unit_price = (ln->>'unit_price')::numeric,
      price_source = case when (ln->>'unit_price')::numeric is distinct from l.unit_price then 'staff' else l.price_source end,
      so_qty = least((ln->>'qty')::numeric, greatest(stk,0)),
      req_qty = greatest((ln->>'qty')::numeric - greatest(stk,0), 0)
    where id = l.id;
    if greatest((ln->>'qty')::numeric - greatest(stk,0), 0) > 0 then
      req := req || jsonb_build_array(jsonb_build_object(
        'part_number', l.part_number, 'description', l.description,
        'qty', greatest((ln->>'qty')::numeric - greatest(stk,0),0), 'unit', l.unit));
    end if;
  end loop;

  delete from order_lines where order_id = p_order and not (id = any(keep));
  if (select count(*) from order_lines where order_id = p_order) = 0 then
    raise exception 'An order needs at least one item.';
  end if;

  update orders set status = 'approved', amended = orders.amended or v_amended,
    approved_by = u.id, approved_at = now()
  where id = p_order returning * into o;

  if jsonb_array_length(req) > 0 then
    insert into requisitions (client_id, order_id, order_no, customer_name, lines)
    values (u.client_id, p_order, o.order_no, cust.name, req);
  end if;

  insert into audit_log (client_id, order_id, actor, action, detail)
  values (u.client_id, p_order, u.id, 'approved', jsonb_build_object('requisition_lines', jsonb_array_length(req)));
  return o;
end $function$


CREATE OR REPLACE FUNCTION public.add_order_line(p_order uuid, p_part text, p_qty numeric)
 RETURNS order_lines
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare u app_users; o orders; c catalog_items; l order_lines;
begin
  u := me();
  if u is null or u.role not in ('staff','admin') then raise exception 'Staff only.'; end if;
  select * into o from orders where id = p_order and client_id = u.client_id;
  if o is null or o.status <> 'pending' then raise exception 'Only pending orders can be edited.'; end if;
  select * into c from catalog_items where client_id = u.client_id and part_number = p_part and active;
  if c is null then raise exception 'Part number % is not in the system.', p_part; end if;
  if exists (select 1 from order_lines where order_id = p_order and part_number = c.part_number) then
    raise exception '% is already on this order. Update the quantity in the table above instead of adding it again.', c.part_number;
  end if;
  insert into order_lines (order_id, part_number, description, unit, qty, unit_price, price_source)
  values (p_order, c.part_number, c.description, c.unit, p_qty,
          slab_price(c.price, c.discount_slabs, p_qty), 'sheet')
  returning * into l;
  update orders set amended = true where id = p_order;
  return l;
end $function$


CREATE OR REPLACE FUNCTION public.reject_order(p_order uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare u app_users; o orders;
begin
  u := me();
  if u is null or u.role not in ('staff','admin') then raise exception 'Staff only.'; end if;
  select * into o from orders where id = p_order and client_id = u.client_id;
  if o is null or o.status <> 'pending' then raise exception 'Only pending orders can be rejected.'; end if;
  update orders set status = 'rejected', reject_reason = coalesce(p_reason,'') where id = p_order;
  insert into audit_log (client_id, order_id, actor, action, detail)
  values (u.client_id, p_order, u.id, 'rejected', jsonb_build_object('reason', p_reason));
end $function$


COMMIT;