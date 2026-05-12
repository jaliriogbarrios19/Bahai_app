-- Migration 008: Dynamic Activity Templates
-- Allows admins to define custom activity types with configurable fields

CREATE TABLE activity_templates (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  grouping_id UUID NOT NULL REFERENCES groupings(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  color TEXT DEFAULT '#2E5C4E',
  icon TEXT DEFAULT 'event',
  fields JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_active BOOLEAN DEFAULT true,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_templates_grouping ON activity_templates(grouping_id);

-- Add template_id and custom_data to activities
ALTER TABLE activities ADD COLUMN IF NOT EXISTS template_id UUID REFERENCES activity_templates(id) ON DELETE SET NULL;
ALTER TABLE activities ADD COLUMN IF NOT EXISTS custom_data JSONB DEFAULT '{}'::jsonb;

CREATE INDEX idx_activities_template ON activities(template_id) WHERE template_id IS NOT NULL;
