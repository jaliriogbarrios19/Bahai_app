-- Migration 005: pgvector — Vector embeddings for RAG
-- Bahá'í Community App
-- NOTE: pgvector must be enabled in Supabase dashboard before running this.

CREATE EXTENSION IF NOT EXISTS vector;

-- ============================================================
-- CHUNKED CONTENT FOR EMBEDDING
-- ============================================================
CREATE TABLE chunked_content (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,

  -- Source identification
  source_type VARCHAR(20) NOT NULL CHECK (source_type IN ('diary_entry', 'activity', 'document')),
  source_id UUID NOT NULL,                     -- FK to diary_entries.id or activities.id
  source_title TEXT NOT NULL,
  folder_path TEXT,                            -- Diary folder for filtering
  grouping_id UUID,                            -- Activity grouping for filtering

  -- Content
  chunk_index INTEGER NOT NULL,                -- Position within source
  chunk_text TEXT NOT NULL,                    -- The text chunk (unencrypted for indexing)
  chunk_hash TEXT NOT NULL,                    -- Hash for change detection

  -- Embedding (1536-dim for text-embedding-3-small or compatible)
  embedding vector(1536),

  -- Metadata
  token_count INTEGER DEFAULT 0,
  consent_granted BOOLEAN DEFAULT false,       -- User must opt-in per source
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- CONSENT REGISTRY
-- ============================================================
CREATE TABLE indexing_consent (
  id UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  resource_type VARCHAR(20) NOT NULL CHECK (resource_type IN ('diary_folder', 'diary_tag', 'grouping')),
  resource_id TEXT NOT NULL,                   -- Folder path, tag name, or grouping UUID
  is_consented BOOLEAN DEFAULT true,
  granted_at TIMESTAMPTZ DEFAULT NOW(),
  revoked_at TIMESTAMPTZ,
  UNIQUE(user_id, resource_type, resource_id)
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_chunked_user ON chunked_content(user_id);
CREATE INDEX idx_chunked_source ON chunked_content(source_type, source_id);
CREATE INDEX idx_chunked_grouping ON chunked_content(grouping_id) WHERE grouping_id IS NOT NULL;
CREATE INDEX idx_chunked_folder ON chunked_content(user_id, folder_path) WHERE folder_path IS NOT NULL;
CREATE INDEX idx_chunked_hash ON chunked_content(user_id, chunk_hash);
CREATE INDEX idx_chunked_consent ON chunked_content(user_id, source_type) WHERE consent_granted = true;

-- IVFFlat index for vector similarity search (good for <1M vectors)
-- For larger datasets, use IVFFlat with more lists or switch to HNSW
CREATE INDEX idx_chunked_embedding ON chunked_content
  USING ivfflat (embedding vector_cosine_ops)
  WITH (lists = 100);

-- ============================================================
-- CONSENT INDEXES
-- ============================================================
CREATE INDEX idx_consent_user ON indexing_consent(user_id);
CREATE INDEX idx_consent_resource ON indexing_consent(user_id, resource_type, resource_id) WHERE is_consented = true;

-- ============================================================
-- SIMILARITY SEARCH FUNCTION
-- ============================================================
CREATE OR REPLACE FUNCTION search_similar_chunks(
  p_user_id UUID,
  p_query_embedding vector(1536),
  p_match_threshold FLOAT DEFAULT 0.7,
  p_match_count INT DEFAULT 10,
  p_folder_filter TEXT DEFAULT NULL,
  p_grouping_filter UUID DEFAULT NULL
)
RETURNS TABLE (
  chunk_id UUID,
  source_type VARCHAR,
  source_id UUID,
  source_title TEXT,
  chunk_text TEXT,
  chunk_index INT,
  similarity FLOAT
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  SELECT
    cc.id,
    cc.source_type,
    cc.source_id,
    cc.source_title,
    cc.chunk_text,
    cc.chunk_index,
    1 - (cc.embedding <=> p_query_embedding) AS similarity
  FROM chunked_content cc
  WHERE cc.user_id = p_user_id
    AND cc.consent_granted = true
    AND (p_folder_filter IS NULL OR cc.folder_path LIKE p_folder_filter || '%')
    AND (p_grouping_filter IS NULL OR cc.grouping_id = p_grouping_filter)
    AND 1 - (cc.embedding <=> p_query_embedding) > p_match_threshold
  ORDER BY cc.embedding <=> p_query_embedding
  LIMIT p_match_count;
END;
$$;

-- ============================================================
-- TRIGGER
-- ============================================================
CREATE TRIGGER trg_chunked_content_updated_at BEFORE UPDATE ON chunked_content FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
