-- Migration 003: Diary Entries & Audio
-- Bahá'í Community App
-- NOTE: These tables store metadata only. Content is encrypted client-side.

CREATE TABLE diary_entries (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,

  -- Metadata (unencrypted for search/filter without decryption)
  title_encrypted TEXT NOT NULL,              -- AES-256-GCM encrypted title
  folder_path TEXT,                            -- Virtual folder path
  tags TEXT[] DEFAULT '{}',                    -- Tags for categorization

  -- Encrypted content stored as base64
  content_encrypted TEXT NOT NULL,             -- Full markdown content, encrypted
  encryption_version diary_encryption_version DEFAULT 'v1_aes256_gcm',
  encryption_iv TEXT NOT NULL,                 -- Initialization vector (base64)
  encryption_tag TEXT NOT NULL,                -- GCM auth tag (base64)

  -- Sync & state
  sync_status sync_status DEFAULT 'local',
  local_id TEXT,                               -- Local Isar ID
  version INTEGER DEFAULT 1,
  backup_enabled BOOLEAN DEFAULT false,        -- User opt-in for cloud backup

  -- Audit
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

-- ============================================================
-- DIARY AUDIO RECORDINGS
-- ============================================================
CREATE TABLE diary_audio (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  entry_id UUID REFERENCES diary_entries(id) ON DELETE SET NULL,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,

  -- Audio metadata
  audio_url TEXT,                              -- Supabase Storage URL
  duration_seconds INTEGER,
  file_size_bytes BIGINT,
  mime_type TEXT DEFAULT 'audio/mp4',          -- .m4a

  -- Transcription
  transcript_text TEXT,                        -- Raw transcript from API
  transcript_status TEXT DEFAULT 'none',       -- 'none','recording','uploading','processing','transcribed','failed'
  transcript_provider VARCHAR(50),            -- 'deepgram','gladia','assemblyai','manual'
  transcript_error TEXT,

  -- Sync
  sync_status sync_status DEFAULT 'local',
  local_id TEXT,

  -- Audit
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- DIARY TEMPLATES
-- ============================================================
CREATE TABLE diary_templates (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  grouping_id UUID,                            -- NULL = global template
  name TEXT NOT NULL,
  description TEXT,
  content_template TEXT NOT NULL,              -- Markdown template with placeholders
  tags TEXT[] DEFAULT '{}',
  created_by UUID REFERENCES auth.users(id),
  is_public BOOLEAN DEFAULT false,             -- Visible to all grouping members
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_diary_entries_user ON diary_entries(user_id);
CREATE INDEX idx_diary_entries_folder ON diary_entries(user_id, folder_path);
CREATE INDEX idx_diary_entries_tags ON diary_entries USING GIN(tags);
CREATE INDEX idx_diary_entries_sync ON diary_entries(sync_status, updated_at);
CREATE INDEX idx_diary_entries_local ON diary_entries(local_id) WHERE local_id IS NOT NULL;

CREATE INDEX idx_diary_audio_entry ON diary_audio(entry_id);
CREATE INDEX idx_diary_audio_user ON diary_audio(user_id);
CREATE INDEX idx_diary_audio_status ON diary_audio(user_id, transcript_status);

CREATE INDEX idx_diary_templates_grouping ON diary_templates(grouping_id);

-- ============================================================
-- TRIGGERS
-- ============================================================
CREATE TRIGGER trg_diary_entries_updated_at BEFORE UPDATE ON diary_entries FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER trg_diary_audio_updated_at BEFORE UPDATE ON diary_audio FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================
-- STORAGE BUCKET POLICY HELPER
-- ============================================================
-- Note: Bucket policies are created in Supabase dashboard or via SQL:
-- CREATE POLICY "Users can access own audio" ON storage.objects
--   FOR ALL USING (auth.uid() = owner);
-- See: 005_rls_policies.sql
