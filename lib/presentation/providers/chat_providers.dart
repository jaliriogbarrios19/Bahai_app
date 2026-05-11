import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/di/injection_container.dart';
import '../../../core/config/app_config.dart';
import '../../../data/cloud/api/deepseek_client.dart';

class UiChatMessage {
  final String role;
  final String content;
  final List<Map<String, String>> sources;
  final DateTime timestamp;

  const UiChatMessage({
    required this.role,
    required this.content,
    this.sources = const [],
    required this.timestamp,
  });

  Map<String, dynamic> toApiMap() => {'role': role, 'content': content};
}

final chatMessagesProvider = StateProvider<List<UiChatMessage>>((ref) => []);

final chatIsLoadingProvider = StateProvider<bool>((ref) => false);

final chatSessionTitleProvider = StateProvider<String>((ref) => 'Nueva conversación');

final chatTokenUsageProvider = StateProvider<int>((ref) => 0);

final chatCostProvider = StateProvider<double>((ref) => 0.0);

final chatModeProvider = StateProvider<String>((ref) => 'byo_api');

final chatApiKeyProvider = StateProvider<String>((ref) => '');

final chatModelProvider = StateProvider<String>((ref) => AppConfig.deepseekFlashModel);

final chatSendMessageProvider = FutureProvider.family<String, ({String message, String? context})>((ref, params) async {
  ref.read(chatIsLoadingProvider.notifier).state = true;

  final userMsg = UiChatMessage(role: 'user', content: params.message, timestamp: DateTime.now());
  final currentMessages = [...ref.read(chatMessagesProvider), userMsg];
  ref.read(chatMessagesProvider.notifier).state = currentMessages;

  final client = sl<DeepSeekClient>();
  final mode = ref.read(chatModeProvider);
  final model = ref.read(chatModelProvider);

  // Build messages array for API: system context + conversation
  final apiMessages = <ChatMessage>[];
  if (params.context != null && params.context!.isNotEmpty) {
    apiMessages.add(ChatMessage(role: 'system', content: params.context!));
  }
  for (final m in currentMessages) {
    apiMessages.add(ChatMessage(role: m.role, content: m.content));
  }

  try {
    DeepSeekResponse response;

    if (mode == 'billed') {
      final supabase = sl<SupabaseClient>();
      final session = supabase.auth.currentSession;
      if (session == null) throw Exception('No autenticado');
      response = await client.chatCompletionBilled(
        functionUrl: '${AppConfig.supabaseUrl}/functions/v1/deepseek-proxy',
        supabaseToken: session.accessToken,
        model: model,
        messages: apiMessages,
      );
    } else {
      final apiKey = ref.read(chatApiKeyProvider);
      if (apiKey.isEmpty) throw Exception('Configura tu API key de DeepSeek en Ajustes');
      response = await client.chatCompletion(
        apiKey: apiKey,
        model: model,
        messages: apiMessages,
      );
    }

    final assistantMsg = UiChatMessage(
      role: 'assistant',
      content: response.content,
      timestamp: DateTime.now(),
    );
    ref.read(chatMessagesProvider.notifier).state = [...currentMessages, assistantMsg];

    final tokens = response.inputTokens + response.outputTokens;
    ref.read(chatTokenUsageProvider.notifier).state =
        ref.read(chatTokenUsageProvider) + tokens;

    final cost = DeepSeekClient.calculateCost(
      model: model,
      inputTokens: response.inputTokens,
      outputTokens: response.outputTokens,
    );
    ref.read(chatCostProvider.notifier).state = ref.read(chatCostProvider) + cost;

    return response.content;
  } catch (e) {
    final errorMsg = UiChatMessage(
      role: 'assistant', content: 'Error: ${e.toString()}', timestamp: DateTime.now(),
    );
    ref.read(chatMessagesProvider.notifier).state = [...currentMessages, errorMsg];
    rethrow;
  } finally {
    ref.read(chatIsLoadingProvider.notifier).state = false;
  }
});

final clearChatProvider = Provider<void Function()>((ref) => () {
  ref.read(chatMessagesProvider.notifier).state = [];
  ref.read(chatTokenUsageProvider.notifier).state = 0;
  ref.read(chatCostProvider.notifier).state = 0.0;
});
