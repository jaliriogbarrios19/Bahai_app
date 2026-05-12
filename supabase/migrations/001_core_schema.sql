-- Migration 001: Core Schema — Multi-tenancy, Groupings, Members
-- Bahá'í Community App - Supabase PostgreSQL

-- ============================================================
-- EXTENSIONS
-- ============================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================
-- ENUMS
-- ============================================================
CREATE TYPE member_role AS ENUM ('admin', 'coordinator', 'member');
CREATE TYPE member_status AS ENUM ('active', 'pending', 'suspended', 'removed');
CREATE TYPE activity_type AS ENUM ('visit', 'community_life', 'campaign', 'other');
CREATE TYPE contact_condition AS ENUM ('bahai', 'sympathizer', 'contact', 'unknown');
CREATE TYPE sync_status AS ENUM ('local', 'synced', 'pending', 'conflict');
CREATE TYPE diary_encryption_version AS ENUM ('v1_aes256_gcm');

-- ============================================================
-- PROFILES (extends Supabase auth.users)
-- ============================================================
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name TEXT NOT NULL,
  phone TEXT,
  avatar_url TEXT,
  preferred_language TEXT DEFAULT 'es',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Auto-create profile on user signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, display_name)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'display_name', split_part(NEW.email, '@', 1)));
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- ============================================================
-- GROUPINGS (multi-tenant container)
-- ============================================================
CREATE TABLE groupings (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  created_by_admin_id UUID NOT NULL REFERENCES auth.users(id),
  sectors JSONB DEFAULT '[]'::jsonb,          -- Ej: [{"id":"s1","name":"Norte"},{"id":"s2","name":"Sur"}]
  cycles JSONB DEFAULT '[]'::jsonb,            -- Ej: [{"id":"c1","name":"Ciclo 1","start":"2024-01-01","end":"2024-03-21"}]
  settings JSONB DEFAULT '{}'::jsonb,          -- Configuración específica de la agrupación
  invitation_code TEXT UNIQUE DEFAULT encode(extensions.gen_random_bytes(6), 'hex'),
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- GROUPING MEMBERS (junction table with role)
-- ============================================================
CREATE TABLE grouping_members (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  grouping_id UUID NOT NULL REFERENCES groupings(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role member_role NOT NULL DEFAULT 'member',
  permissions JSONB DEFAULT '{
    "can_edit_activities": false,
    "can_view_reports": true,
    "can_manage_members": false,
    "can_edit_sectors": false,
    "can_export_data": false,
    "can_use_ai": true
  }'::jsonb,
  status member_status NOT NULL DEFAULT 'pending',
  invited_by UUID REFERENCES auth.users(id),
  joined_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(grouping_id, user_id)
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_grouping_members_user ON grouping_members(user_id);
CREATE INDEX idx_grouping_members_grouping ON grouping_members(grouping_id);
CREATE INDEX idx_grouping_members_role ON grouping_members(grouping_id, role);
CREATE INDEX idx_groupings_invitation ON groupings(invitation_code) WHERE invitation_code IS NOT NULL;

-- ============================================================
-- TRIGGERS for updated_at
-- ============================================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER trg_groupings_updated_at BEFORE UPDATE ON groupings FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER trg_grouping_members_updated_at BEFORE UPDATE ON grouping_members FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
