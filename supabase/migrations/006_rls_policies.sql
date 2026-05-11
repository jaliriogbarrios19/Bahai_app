-- Migration 006: Row-Level Security Policies
-- Bahá'í Community App
-- ALL policies enforce proper data isolation between users and groupings.

-- ============================================================
-- ENABLE RLS ON ALL TABLES
-- ============================================================
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE groupings ENABLE ROW LEVEL SECURITY;
ALTER TABLE grouping_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE activity_audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE diary_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE diary_audio ENABLE ROW LEVEL SECURITY;
ALTER TABLE diary_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_chat_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE billing_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE billing_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE pricing_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE chunked_content ENABLE ROW LEVEL SECURITY;
ALTER TABLE indexing_consent ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- PROFILES
-- ============================================================
-- Users can read any profile (for display names in member lists)
-- but can only update their own
CREATE POLICY "Profiles are viewable by authenticated users"
  ON profiles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can update own profile"
  ON profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- ============================================================
-- GROUPINGS
-- ============================================================
-- Members can view groupings they belong to
CREATE POLICY "Members can view their groupings"
  ON groupings FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = groupings.id
        AND user_id = auth.uid()
        AND status = 'active'
    )
  );

-- Admins can create groupings
CREATE POLICY "Anyone can create a grouping"
  ON groupings FOR INSERT
  TO authenticated
  WITH CHECK (created_by_admin_id = auth.uid());

-- Only admins can update grouping settings
CREATE POLICY "Admins can update grouping"
  ON groupings FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = groupings.id
        AND user_id = auth.uid()
        AND role = 'admin'
        AND status = 'active'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = groupings.id
        AND user_id = auth.uid()
        AND role = 'admin'
        AND status = 'active'
    )
  );

-- Only admin can delete grouping (soft-delete via is_active)
CREATE POLICY "Admins can delete grouping"
  ON groupings FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = groupings.id
        AND user_id = auth.uid()
        AND role = 'admin'
        AND status = 'active'
    )
  );

-- ============================================================
-- GROUPING MEMBERS
-- ============================================================
-- Members can see other members in their groupings
CREATE POLICY "Members can view group roster"
  ON grouping_members FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members gm
      WHERE gm.grouping_id = grouping_members.grouping_id
        AND gm.user_id = auth.uid()
        AND gm.status = 'active'
    )
  );

-- Users can request to join (INSERT with pending status)
CREATE POLICY "Users can request to join grouping"
  ON grouping_members FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND status = 'pending'
    AND role = 'member'
  );

-- Admins can update member roles/permissions/status
CREATE POLICY "Admins can manage members"
  ON grouping_members FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members gm
      WHERE gm.grouping_id = grouping_members.grouping_id
        AND gm.user_id = auth.uid()
        AND gm.role = 'admin'
        AND gm.status = 'active'
    )
  );

-- ============================================================
-- ACTIVITIES
-- ============================================================
-- Members can view activities in their groupings
CREATE POLICY "Members can view activities"
  ON activities FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = activities.grouping_id
        AND user_id = auth.uid()
        AND status = 'active'
    )
    AND deleted_at IS NULL
  );

-- Members with edit permission or coordinators can insert
CREATE POLICY "Authorized users can create activities"
  ON activities FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = activities.grouping_id
        AND user_id = auth.uid()
        AND status = 'active'
        AND (
          role IN ('admin', 'coordinator')
          OR (permissions->>'can_edit_activities')::boolean = true
        )
    )
    AND created_by = auth.uid()
  );

-- Author can update their own activities; admins can update any
CREATE POLICY "Authorized users can update activities"
  ON activities FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = activities.grouping_id
        AND user_id = auth.uid()
        AND status = 'active'
        AND (
          role IN ('admin', 'coordinator')
          OR (permissions->>'can_edit_activities')::boolean = true
          OR activities.user_id = auth.uid()
        )
    )
  );

-- Only admins can soft-delete
CREATE POLICY "Admins can delete activities"
  ON activities FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM grouping_members
      WHERE grouping_id = activities.grouping_id
        AND user_id = auth.uid()
        AND role = 'admin'
        AND status = 'active'
    )
  );

-- ============================================================
-- ACTIVITY AUDIT LOG
-- ============================================================
CREATE POLICY "Members can view audit log"
  ON activity_audit_log FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM activities a
      JOIN grouping_members gm ON gm.grouping_id = a.grouping_id
      WHERE a.id = activity_audit_log.activity_id
        AND gm.user_id = auth.uid()
        AND gm.status = 'active'
    )
  );

-- ============================================================
-- DIARY ENTRIES (strictest policies — 100% private)
-- ============================================================
CREATE POLICY "Users own their diary entries"
  ON diary_entries FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() AND deleted_at IS NULL);

CREATE POLICY "Users create own diary entries"
  ON diary_entries FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users update own diary entries"
  ON diary_entries FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users delete own diary entries"
  ON diary_entries FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());

-- ============================================================
-- DIARY AUDIO
-- ============================================================
CREATE POLICY "Users own their audio"
  ON diary_audio FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- ============================================================
-- DIARY TEMPLATES
-- ============================================================
-- Public templates visible to all; private only to grouping members
CREATE POLICY "View available templates"
  ON diary_templates FOR SELECT
  TO authenticated
  USING (
    is_public = true
    OR (
      grouping_id IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM grouping_members
        WHERE grouping_id = diary_templates.grouping_id
          AND user_id = auth.uid()
          AND status = 'active'
      )
    )
  );

-- ============================================================
-- USER API KEYS (absolutely private)
-- ============================================================
CREATE POLICY "Users own their API keys"
  ON user_api_keys FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- ============================================================
-- AI CHAT SESSIONS & MESSAGES
-- ============================================================
CREATE POLICY "Users own their chat sessions"
  ON ai_chat_sessions FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users own their chat messages"
  ON ai_chat_messages FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM ai_chat_sessions
      WHERE id = ai_chat_messages.session_id
        AND user_id = auth.uid()
    )
  );

CREATE POLICY "Users insert own chat messages"
  ON ai_chat_messages FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM ai_chat_sessions
      WHERE id = ai_chat_messages.session_id
        AND user_id = auth.uid()
    )
  );

-- ============================================================
-- BILLING
-- ============================================================
CREATE POLICY "Users own their billing account"
  ON billing_accounts FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users view own transactions"
  ON billing_transactions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM billing_accounts
      WHERE id = billing_transactions.account_id
        AND user_id = auth.uid()
    )
  );

-- Pricing config is read-only for authenticated users
CREATE POLICY "Pricing visible to all users"
  ON pricing_config FOR SELECT
  TO authenticated
  USING (is_active = true);

-- ============================================================
-- CHUNKED CONTENT (RAG)
-- ============================================================
CREATE POLICY "Users see own chunks with consent"
  ON chunked_content FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() AND consent_granted = true);

CREATE POLICY "Users insert own chunks"
  ON chunked_content FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- System (Edge Functions) can manage chunks via service_role
-- No update policy for users — chunks are regenerated

-- ============================================================
-- INDEXING CONSENT
-- ============================================================
CREATE POLICY "Users manage own consent"
  ON indexing_consent FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- ============================================================
-- STORAGE BUCKET POLICIES (for diary_audio files)
-- ============================================================
-- These policies apply to Supabase Storage buckets.
-- Execute separately via Supabase SQL editor or dashboard.

/*
-- Create the bucket first:
INSERT INTO storage.buckets (id, name, public)
VALUES ('diary_audio', 'diary_audio', false);

-- Users can only access their own audio files
CREATE POLICY "Users can upload own audio"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'diary_audio'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can read own audio"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'diary_audio'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can delete own audio"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'diary_audio'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
*/
