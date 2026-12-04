-- =============================================================================
-- Supabase Backup: Chai-v2
-- Project ID: jkkogxlwubgtgaexslbd
-- Region: ap-south-1
-- Exported: 2026-12-04
--
-- To restore: create a new Supabase project, then run this SQL via the
-- SQL Editor or psql. Auth-related FKs are commented out since auth.users
-- is managed by Supabase Auth and populated separately.
-- =============================================================================

BEGIN;

-- ---------------------------------------------------------------------------
-- Extensions
-- ---------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.profiles (
    id uuid NOT NULL,
    firm_name text NOT NULL DEFAULT ''::text,
    licence_no text NOT NULL DEFAULT ''::text,
    gstin text NOT NULL DEFAULT ''::text,
    pan text NOT NULL DEFAULT ''::text,
    ad_code text NOT NULL DEFAULT ''::text,
    address text NOT NULL DEFAULT ''::text,
    port text NOT NULL DEFAULT ''::text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT profiles_pkey PRIMARY KEY (id)
);
-- FK to auth.users is commented out; re-enable after Supabase Auth users exist:
-- ALTER TABLE public.profiles ADD CONSTRAINT profiles_id_fkey
--   FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE TABLE IF NOT EXISTS public.iec_directory (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    iec text NOT NULL,
    name text NOT NULL,
    gstin text NOT NULL DEFAULT ''::text,
    ad_code text NOT NULL DEFAULT ''::text,
    address text NOT NULL DEFAULT ''::text,
    epcg_active boolean NOT NULL DEFAULT false,
    epcg_lic text NOT NULL DEFAULT ''::text,
    notes text NOT NULL DEFAULT ''::text,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT iec_directory_pkey PRIMARY KEY (id),
    CONSTRAINT iec_directory_user_id_iec_key UNIQUE (user_id, iec),
    CONSTRAINT iec_directory_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.filings (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    type text NOT NULL,
    status text NOT NULL DEFAULT 'draft'::text,
    data jsonb NOT NULL DEFAULT '{}'::jsonb,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT filings_pkey PRIMARY KEY (id),
    CONSTRAINT filings_status_check CHECK (status = ANY (ARRAY['draft'::text, 'complete'::text])),
    CONSTRAINT filings_type_check CHECK (type = ANY (ARRAY['BE'::text, 'SB'::text])),
    CONSTRAINT filings_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- Indexes (non-primary-key)
-- ---------------------------------------------------------------------------
-- iec_directory_user_id_iec_key is created inline as UNIQUE above.

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------

-- profiles
INSERT INTO public.profiles (id, firm_name, licence_no, gstin, pan, ad_code, address, port, created_at, updated_at) VALUES ('cc478de8-0b9b-4cbf-81a3-aa4e682a852d', '', '', '', '', '', '', '', '2026-09-24T08:53:50.132412+00:00', '2026-09-24T08:53:50.132412+00:00');
INSERT INTO public.profiles (id, firm_name, licence_no, gstin, pan, ad_code, address, port, created_at, updated_at) VALUES ('bca182ec-0b13-46f0-b9f8-d0df3fe3f29d', '', '', '', '', '', '', '', '2026-12-03T09:33:20.540264+00:00', '2026-12-03T09:33:20.540264+00:00');

-- iec_directory
INSERT INTO public.iec_directory (id, user_id, iec, name, gstin, ad_code, address, epcg_active, epcg_lic, notes, created_at) VALUES ('18025da3-ca84-4532-9676-c89b39ddb87a', 'bca182ec-0b13-46f0-b9f8-d0df3fe3f29d', '0215902840', 'INDO JAPAN HOROLOGICALS', '', '', '', false, '', '', '2026-12-03T09:34:24.623213+00:00');
INSERT INTO public.iec_directory (id, user_id, iec, name, gstin, ad_code, address, epcg_active, epcg_lic, notes, created_at) VALUES ('db13700f-8b79-45da-bc61-14aab04c292a', 'bca182ec-0b13-46f0-b9f8-d0df3fe3f29d', '0503004022', 'indo japan', '', '', '', false, '', '', '2026-12-04T10:40:16.665749+00:00');

-- filings (empty)

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.iec_directory ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.filings ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------------------
-- RLS Policies
-- ---------------------------------------------------------------------------

CREATE POLICY profiles_own ON public.profiles
    FOR ALL
    TO public
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

CREATE POLICY iec_own ON public.iec_directory
    FOR ALL
    TO public
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY filings_own ON public.filings
    FOR ALL
    TO public
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

COMMIT;
