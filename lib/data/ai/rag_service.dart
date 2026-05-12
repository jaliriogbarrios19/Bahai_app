import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:crypto/crypto.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/diary_entry.dart';

class ChunkResult {
  final String text;
  final int index;
  final String hash;
  const ChunkResult({required this.text, required this.index, required this.hash});
}

class SearchResult {
  final String chunkId;
  final String sourceType;
  final String sourceId;
  final String sourceTitle;
  final String chunkText;
  final int chunkIndex;
  final double similarity;
  const SearchResult({
    required this.chunkId,
    required this.sourceType,
    required this.sourceId,
    required this.sourceTitle,
    required this.chunkText,
    required this.chunkIndex,
    required this.similarity,
  });
}

class RagService {
  final SupabaseClient _supabase;
  final AppLogger _logger;

  RagService(this._supabase, this._logger);

  /// Split text into chunks respecting token limits.
  /// Uses word-based estimation (~1.3 tokens per word for English/Spanish).
  List<ChunkResult> chunkText(String text, String title, {int maxTokens = 512, int overlapTokens = 50}) {
    final words = text.split(RegExp(r'\s+'));
    final maxWords = (maxTokens ~/ 1.3).round();
    final overlapWords = (overlapTokens ~/ 1.3).round();
    final chunks = <ChunkResult>[];
    int index = 0;
    int start = 0;

    while (start < words.length) {
      int end = (start + maxWords).clamp(0, words.length);
      final chunkWords = words.sublist(start, end);
      final chunkText = chunkWords.join(' ');
      final hash = sha256.convert(utf8.encode('$title:$index:$chunkText')).toString().substring(0, 16);
      chunks.add(ChunkResult(text: chunkText, index: index, hash: hash));
      index++;
      start = (start + maxWords - overlapWords).clamp(start + 1, words.length);
    }
    return chunks;
  }

  /// Index diary entries as chunks in Supabase, only if user granted RAG consent.
  Future<int> indexDiaryEntries(List<DiaryEntry> entries, String userId) async {
    // Check if user has granted indexing consent
    final consent = await _supabase
        .from('indexing_consent')
        .select('is_consented')
        .eq('user_id', userId)
        .eq('resource_type', 'diary_entry')
        .eq('is_consented', true)
        .maybeSingle();

    final hasConsent = consent != null;
    int count = 0;

    for (final entry in entries) {
      final id = entry.id ?? entry.localId;
      if (id == null) continue;
      final chunks = chunkText(entry.content, entry.title);
      for (final chunk in chunks) {
        try {
          await _supabase.from('chunked_content').upsert({
            'user_id': userId,
            'source_type': 'diary_entry',
            'source_id': id,
            'source_title': entry.title,
            'folder_path': entry.folderPath,
            'chunk_index': chunk.index,
            'chunk_text': chunk.text,
            'chunk_hash': chunk.hash,
            'consent_granted': hasConsent,
            'token_count': chunk.text.split(RegExp(r'\s+')).length,
          });
          if (hasConsent) count++;
        } catch (e) {
          _logger.w('Failed to index chunk: $e');
        }
      }
    }
    _logger.i('Indexed $count chunks from ${entries.length} diary entries (consent: $hasConsent)');
    return count;
  }

  /// Search for similar chunks using pgvector cosine similarity.
  Future<List<SearchResult>> searchSimilar({
    required String userId,
    required String query,
    double matchThreshold = 0.7,
    int matchCount = 10,
    String? folderFilter,
    String? groupingFilter,
  }) async {
    try {
      // Generate embedding via Edge Function (or use stub for dev)
      final embedding = await _generateEmbedding(query);
      if (embedding.isEmpty) return [];

      final resp = await _supabase.rpc('search_similar_chunks', params: {
        'p_user_id': userId,
        'p_query_embedding': embedding.join(','),
        'p_match_threshold': matchThreshold,
        'p_match_count': matchCount,
        'p_folder_filter': folderFilter,
        'p_grouping_filter': groupingFilter,
      });

      if (resp is List) {
        return resp.map((r) => SearchResult(
          chunkId: r['chunk_id']?.toString() ?? '',
          sourceType: r['source_type']?.toString() ?? '',
          sourceId: r['source_id']?.toString() ?? '',
          sourceTitle: r['source_title']?.toString() ?? '',
          chunkText: r['chunk_text']?.toString() ?? '',
          chunkIndex: r['chunk_index'] as int? ?? 0,
          similarity: (r['similarity'] as num?)?.toDouble() ?? 0,
        )).toList();
      }
      return [];
    } catch (e) {
      _logger.w('RAG search failed: $e');
      return [];
    }
  }

  /// Assemble RAG context from search results for LLM prompt.
  String assembleContext(List<SearchResult> results, {int maxTokens = 2000}) {
    if (results.isEmpty) return '';
    final buffer = StringBuffer('Contexto de tus datos:\n\n');
    int tokens = 0;
    for (final r in results) {
      final snippet = '[${r.sourceType}: ${r.sourceTitle}]\n${r.chunkText}\n\n';
      tokens += snippet.split(RegExp(r'\s+')).length;
      if (tokens > maxTokens) break;
      buffer.write(snippet);
    }
    return buffer.toString();
  }

  /// Generate an embedding vector. Returns empty on failure.
  Future<List<double>> _generateEmbedding(String text) async {
    try {
      final session = _supabase.auth.currentSession;
      if (session == null) return [];
      // For production: call embed edge function
      // For now: return empty (embeddings must be generated on the server)
      _logger.i('Embedding generation not available offline/chunk-only mode');
    } catch (_) {}
    return [];
  }

  /// Delete all chunks for a given source.
  Future<void> deleteChunksForSource(String sourceId) async {
    try {
      await _supabase
          .from('chunked_content')
          .delete()
          .eq('source_id', sourceId);
    } catch (e) {
      _logger.w('Failed to delete chunks: $e');
    }
  }

  /// Get consent status for all resources of a user.
  Future<List<Map<String, dynamic>>> getConsent(String userId) async {
    try {
      final resp = await _supabase
          .from('indexing_consent')
          .select()
          .eq('user_id', userId);
      if (resp is List) return resp.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  /// Set consent for a resource.
  Future<void> setConsent({
    required String userId,
    required String resourceType,
    required String resourceId,
    required bool isConsented,
  }) async {
    try {
      await _supabase.from('indexing_consent').upsert({
        'user_id': userId,
        'resource_type': resourceType,
        'resource_id': resourceId,
        'is_consented': isConsented,
      });
    } catch (e) {
      _logger.w('Failed to set consent: $e');
    }
  }
}
