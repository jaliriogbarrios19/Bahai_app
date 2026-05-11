import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../../core/logging/app_logger.dart';

/// Client for DeepSeek API integration.
/// Supports both direct (BYO-API) and proxied (billed) modes.
class DeepSeekClient {
  final Dio _dio;
  final AppLogger _logger;

  DeepSeekClient(this._dio, this._logger) {
    _dio.options = BaseOptions(
      baseUrl: AppConfig.deepseekDefaultBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
      headers: {
        'Content-Type': 'application/json',
      },
    );
  }

  /// Send a chat completion request using a user's API key (BYO-API mode).
  Future<DeepSeekResponse> chatCompletion({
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

      return DeepSeekResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logger.e('DeepSeek API error', e);
      throw DeepSeekException(
        message: e.response?.data?['error']?['message'] ?? e.message ?? 'Unknown error',
        statusCode: e.response?.statusCode ?? 500,
      );
    }
  }

  /// Send a chat completion via Supabase Edge Function (billed mode).
  Future<DeepSeekResponse> chatCompletionBilled({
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

      return DeepSeekResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logger.e('DeepSeek billed API error', e);
      if (e.response?.statusCode == 402) {
        throw DeepSeekException(
          message: 'Saldo insuficiente. Recarga tu cuenta para continuar.',
          statusCode: 402,
        );
      }
      throw DeepSeekException(
        message: e.response?.data?['error'] ?? e.message ?? 'Unknown error',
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
        },
      );

      final embedding = response.data['embedding'] as List<dynamic>;
      return embedding.cast<double>();
    } on DioException catch (e) {
      _logger.e('Embedding generation error', e);
      throw DeepSeekException(
        message: 'Failed to generate embedding: ${e.message}',
        statusCode: e.response?.statusCode ?? 500,
      );
    }
  }

  /// Calculate cost for tokens used.
  static double calculateCost({
    required String model,
    required int inputTokens,
    required int outputTokens,
  }) {
    double inputPrice;
    double outputPrice;

    if (model == AppConfig.deepseekProModel) {
      inputPrice = AppConfig.deepseekProPricePer1MInput;
      outputPrice = AppConfig.deepseekProPricePer1MOutput;
    } else {
      inputPrice = AppConfig.deepseekFlashPricePer1MInput;
      outputPrice = AppConfig.deepseekFlashPricePer1MOutput;
    }

    final inputCost = (inputTokens / 1000000) * inputPrice;
    final outputCost = (outputTokens / 1000000) * outputPrice;
    final total = (inputCost + outputCost) * AppConfig.billingMarkupMultiplier;

    return double.parse(total.toStringAsFixed(8));
  }
}

/// Chat message for DeepSeek API.
class ChatMessage {
  final String role;
  final String content;

  const ChatMessage({required this.role, required this.content});

  Map<String, dynamic> toMap() => {
    'role': role,
    'content': content,
  };
}

/// DeepSeek API response.
class DeepSeekResponse {
  final String id;
  final String model;
  final String content;
  final int inputTokens;
  final int outputTokens;
  final String finishReason;

  DeepSeekResponse({
    required this.id,
    required this.model,
    required this.content,
    required this.inputTokens,
    required this.outputTokens,
    required this.finishReason,
  });

  factory DeepSeekResponse.fromJson(Map<String, dynamic> json) {
    final choice = (json['choices'] as List).first as Map<String, dynamic>;
    final usage = json['usage'] as Map<String, dynamic>;

    return DeepSeekResponse(
      id: json['id'] as String? ?? '',
      model: json['model'] as String? ?? '',
      content: choice['message']?['content'] as String? ?? '',
      inputTokens: usage['prompt_tokens'] as int? ?? 0,
      outputTokens: usage['completion_tokens'] as int? ?? 0,
      finishReason: choice['finish_reason'] as String? ?? 'stop',
    );
  }
}

class DeepSeekException implements Exception {
  final String message;
  final int statusCode;

  DeepSeekException({required this.message, required this.statusCode});

  @override
  String toString() => 'DeepSeekException($statusCode): $message';
}
