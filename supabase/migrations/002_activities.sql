-- Migration 002: Activities Table
-- Bahá'í Community App

CREATE TABLE activities (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  grouping_id UUID NOT NULL REFERENCES groupings(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,

  -- Core fields matching the original app form
  type activity_type NOT NULL DEFAULT 'visit',
  date DATE NOT NULL,
  cycle VARCHAR(100),
  sector VARCHAR(100),

  -- Visit details
  visited_name TEXT,
  condition contact_condition DEFAULT 'unknown',
  is_new_home BOOLEAN DEFAULT false,
  prayer_held BOOLEAN DEFAULT false,

  -- Campaign fields
  is_expansion_campaign BOOLEAN DEFAULT false,
  teachers JSONB DEFAULT '[]'::jsonb,          -- Ej: ["María García", "Juan Pérez"]
  purpose TEXT,
  num_persons INTEGER,

  -- Metadata
  notes TEXT,
  created_by UUID NOT NULL REFERENCES auth.users(id),
  updated_by UUID REFERENCES auth.users(id),

  -- Sync
  sync_status sync_status DEFAULT 'local',
  local_id TEXT,                               -- ID en dispositivo local (Isar)
  sync_hash TEXT,                              -- Hash for conflict detection
  version INTEGER DEFAULT 1,

  -- Audit
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  deleted_at TIMESTAMPTZ                       -- Soft delete
);

-- ============================================================
-- ACTIVITY AUDIT LOG
-- ============================================================
CREATE TABLE activity_audit_log (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id),
  action TEXT NOT NULL,                        -- 'created', 'updated', 'deleted', 'restored'
  changes JSONB DEFAULT '{}'::jsonb,           -- { "field": {"old": "...", "new": "..."} }
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_activities_grouping ON activities(grouping_id);
CREATE INDEX idx_activities_date ON activities(grouping_id, date DESC);
CREATE INDEX idx_activities_sector ON activities(grouping_id, sector);
CREATE INDEX idx_activities_cycle ON activities(grouping_id, cycle);
CREATE INDEX idx_activities_user ON activities(user_id);
CREATE INDEX idx_activities_type ON activities(grouping_id, type);
CREATE INDEX idx_activities_sync ON activities(sync_status, updated_at);
CREATE INDEX idx_activities_local_id ON activities(local_id) WHERE local_id IS NOT NULL;

CREATE INDEX idx_activity_audit_activity ON activity_audit_log(activity_id);
CREATE INDEX idx_activity_audit_user ON activity_audit_log(user_id);

-- ============================================================
-- TRIGGERS
-- ============================================================
CREATE TRIGGER trg_activities_updated_at BEFORE UPDATE ON activities FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================
-- AUDIT LOG TRIGGER
-- ============================================================
CREATE OR REPLACE FUNCTION log_activity_changes()
RETURNS TRIGGER AS $$
DECLARE
  changes_json JSONB;
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO activity_audit_log (activity_id, user_id, action, changes)
    VALUES (NEW.id, NEW.updated_by, 'created', to_jsonb(NEW));
  ELSIF TG_OP = 'UPDATE' THEN
    -- Compute only changed fields
    SELECT jsonb_object_agg(key, jsonb_build_object('old', old_val, 'new', new_val))
    INTO changes_json
    FROM (
      SELECT key, old_val, new_val
      FROM jsonb_each(to_jsonb(OLD)) AS old_rows(key, old_val)
      JOIN jsonb_each(to_jsonb(NEW)) AS new_rows(key, new_val) USING (key)
      WHERE old_val IS DISTINCT FROM new_val
        AND key NOT IN ('updated_at', 'sync_hash', 'version')
    ) diffs;

    IF changes_json IS NOT NULL AND changes_json <> '{}'::jsonb THEN
      INSERT INTO activity_audit_log (activity_id, user_id, action, changes)
      VALUES (NEW.id, COALESCE(NEW.updated_by, NEW.created_by), 'updated', changes_json);
    END IF;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO activity_audit_log (activity_id, user_id, action, changes)
    VALUES (OLD.id, auth.uid(), 'deleted', to_jsonb(OLD));
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_activity_audit
  AFTER INSERT OR UPDATE OR DELETE ON activities
  FOR EACH ROW EXECUTE FUNCTION log_activity_changes();

-- ============================================================
-- HELPER FUNCTION: Get user's role in a grouping
-- ============================================================
CREATE OR REPLACE FUNCTION get_user_role_in_grouping(p_grouping_id UUID)
RETURNS member_role AS $$
  SELECT role FROM grouping_members
  WHERE grouping_id = p_grouping_id
    AND user_id = auth.uid()
    AND status = 'active';
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- ============================================================
-- HELPER FUNCTION: Check if user can edit activities
-- ============================================================
CREATE OR REPLACE FUNCTION can_edit_activities(p_grouping_id UUID)
RETURNS BOOLEAN AS $$
  SELECT COALESCE(
    (permissions->>'can_edit_activities')::boolean OR role = 'admin',
    false
  )
  FROM grouping_members
  WHERE grouping_id = p_grouping_id
    AND user_id = auth.uid()
    AND status = 'active';
$$ LANGUAGE sql STABLE SECURITY DEFINER;
