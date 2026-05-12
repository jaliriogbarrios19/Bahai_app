import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../../core/logging/app_logger.dart';

/// Generic LLM provider via OpenRouter API.
/// Supports both direct (BYO-API) and proxied (billed) modes.
class LlmProvider {
  final Dio _dio;
  final AppLogger _logger;

  LlmProvider(this._dio, this._logger) {
    _dio.options = BaseOptions(
      baseUrl: AppConfig.openrouterBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
      headers: {
        'Content-Type': 'application/json',
        'HTTP-Referer': AppConfig.openrouterReferer,
      },
    );
  }

  /// Send a chat completion using a user's API key (BYO-API mode).
  Future<LlmResponse> chatCompletion({
    required String apiKey,
    required String model,
    required List<ChatMessage> messages,
    double temperature = 0.7,
    int maxTokens = 4096,
  }) async {
    try {
      final response = await _dio.post(
        '/chat/completions',
        options: Options(
          headers: {'Authorization': 'Bearer $apiKey'},
        ),
        data: {
          'model': model,
          'messages': messages.map((m) => m.toMap()).toList(),
          'temperature': temperature,
          'max_tokens': maxTokens,
          'stream': false,
        },
      );

      return LlmResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logger.e('LLM API error', e);
      throw LlmException(
        message: (e.response?.data?['error']?['message'] as String?) ?? e.message ?? 'Unknown error',
        statusCode: e.response?.statusCode ?? 500,
      );
    }
  }

  /// Send a chat completion via Supabase Edge Function (billed mode).
  Future<LlmResponse> chatCompletionBilled({
    required String functionUrl,
    required String supabaseToken,
    required String model,
    required List<ChatMessage> messages,
    double temperature = 0.7,
    int maxTokens = 4096,
  }) async {
    try {
      final response = await _dio.post(
        functionUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer $supabaseToken',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'model': model,
          'messages': messages.map((m) => m.toMap()).toList(),
          'temperature': temperature,
          'max_tokens': maxTokens,
        },
      );

      return LlmResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logger.e('LLM billed API error', e);
      if (e.response?.statusCode == 402) {
        throw LlmException(
          message: 'Saldo insuficiente. Recarga tu cuenta para continuar.',
          statusCode: 402,
        );
      }
      throw LlmException(
        message: (e.response?.data?['error'] as String?) ?? e.message ?? 'Unknown error',
        statusCode: e.response?.statusCode ?? 500,
      );
    }
  }

  /// Generate embeddings for RAG (via Supabase Edge Function).
  Future<List<double>> generateEmbedding({
    required String functionUrl,
    required String supabaseToken,
    required String text,
  }) async {
    try {
      final response = await _dio.post(
        functionUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer $supabaseToken',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'text': text,
          'model': AppConfig.embeddingModel,
        },
      );

      final embedding = response.data['embedding'] as List<dynamic>;
      return embedding.cast<double>();
    } on DioException catch (e) {
      _logger.e('Embedding generation error', e);
      throw LlmException(
        message: 'Failed to generate embedding: ${e.message}',
        statusCode: e.response?.statusCode ?? 500,
      );
    }
  }

  /// Calculate cost for tokens used. Supports Mistral and Qwen models.
  static double calculateCost({
    required String model,
    required int inputTokens,
    required int outputTokens,
  }) {
    double inputPrice;
    double outputPrice;

    if (model.startsWith('mistralai/')) {
      inputPrice = AppConfig.mistralSmallInputPrice;
      outputPrice = AppConfig.mistralSmallOutputPrice;
    } else if (model.startsWith('qwen/')) {
      inputPrice = AppConfig.qwen14bInputPrice;
      outputPrice = AppConfig.qwen14bOutputPrice;
    } else {
      inputPrice = AppConfig.mistralSmallInputPrice;
      outputPrice = AppConfig.mistralSmallOutputPrice;
    }

    final inputCost = (inputTokens / 1000000) * inputPrice;
    final outputCost = (outputTokens / 1000000) * outputPrice;
    final total = (inputCost + outputCost) * AppConfig.billingMarkupMultiplier;

    return double.parse(total.toStringAsFixed(8));
  }
}

/// Chat message for LLM API.
class ChatMessage {
  final String role;
  final String content;

  const ChatMessage({required this.role, required this.content});

  Map<String, dynamic> toMap() => {
    'role': role,
    'content': content,
  };
}

/// LLM API response (OpenAI-compatible format).
class LlmResponse {
  final String id;
  final String model;
  final String content;
  final int inputTokens;
  final int outputTokens;
  final String finishReason;

  LlmResponse({
    required this.id,
    required this.model,
    required this.content,
    required this.inputTokens,
    required this.outputTokens,
    required this.finishReason,
  });

  factory LlmResponse.fromJson(Map<String, dynamic> json) {
    final choice = (json['choices'] as List).first as Map<String, dynamic>;
    final usage = json['usage'] as Map<String, dynamic>;

    return LlmResponse(
      id: json['id'] as String? ?? '',
      model: json['model'] as String? ?? '',
      content: choice['message']?['content'] as String? ?? '',
      inputTokens: usage['prompt_tokens'] as int? ?? 0,
      outputTokens: usage['completion_tokens'] as int? ?? 0,
      finishReason: choice['finish_reason'] as String? ?? 'stop',
    );
  }
}

class LlmException implements Exception {
  final String message;
  final int statusCode;

  LlmException({required this.message, required this.statusCode});

  @override
  String toString() => 'LlmException($statusCode): $message';
}
