import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/chat_providers.dart';
import '../../../core/config/app_config.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _ragEnabled = false;
  String _ragContext = '';

  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();

    ref.read(chatSendMessageProvider((
      message: text,
      context: _ragEnabled ? _ragContext : null,
    )));
  }

  Future<void> _fetchRagContext(String query) async {
    // Stub: RAG context would be fetched from RagService
    // In production, call searchSimilar and assembleContext
    _ragContext = '';
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messages = ref.watch(chatMessagesProvider);
    final isLoading = ref.watch(chatIsLoadingProvider);
    final tokens = ref.watch(chatTokenUsageProvider);
    final cost = ref.watch(chatCostProvider);
    final model = ref.watch(chatModelProvider);
    final clearChat = ref.read(clearChatProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat IA'),
        actions: [
          _ModelChip(model: model, theme: theme),
          IconButton(icon: const Icon(Icons.add_comment), tooltip: 'Nuevo chat', onPressed: clearChat),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text('Tokens: ${_formatNumber(tokens)} — \$${cost.toStringAsFixed(4)}',
                    style: theme.textTheme.bodySmall),
              ),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(
                value: 'rag',
                checked: _ragEnabled,
                child: const Text('Búsqueda RAG'),
              ),
              const PopupMenuItem(value: 'clear', child: Text('Limpiar conversación')),
            ],
            onSelected: (v) {
              if (v == 'rag') setState(() => _ragEnabled = !_ragEnabled);
              if (v == 'clear') clearChat();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_ragEnabled)
            Container(
              color: theme.colorScheme.primary.withValues(alpha: 0.05),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.search, size: 14, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  Text('Búsqueda RAG activada', style: TextStyle(fontSize: 12, color: theme.colorScheme.primary)),
                ],
              ),
            ),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_outlined, size: 64,
                            color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                        const SizedBox(height: 16),
                        Text('Chat con IA', style: theme.textTheme.headlineMedium),
                        const SizedBox(height: 8),
                        Text('Pregunta sobre tu diario y actividades.\nTus datos están indexados de forma segura.',
                            textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: messages.length + (isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= messages.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return _MessageBubble(message: messages[index], theme: theme);
                    },
                  ),
          ),
          if (isLoading)
            const LinearProgressIndicator(),
          _InputBar(
            controller: _controller,
            isLoading: isLoading,
            onSend: _sendMessage,
            theme: theme,
          ),
        ],
      ),
    );
  }

  String _formatNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}

class _MessageBubble extends StatelessWidget {
  final UiChatMessage message;
  final ThemeData theme;
  const _MessageBubble({required this.message, required this.theme});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    final time = '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: isUser ? const Radius.circular(16) : const Radius.circular(4),
                bottomRight: isUser ? const Radius.circular(4) : const Radius.circular(16),
              ),
            ),
            child: isUser
                ? Text(message.content, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimary))
                : Text(message.content, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '${isUser ? 'Tú' : 'IA'} · $time',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10, color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
            ),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final VoidCallback onSend;
  final ThemeData theme;
  const _InputBar({required this.controller, required this.isLoading, required this.onSend, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: controller,
              enabled: !isLoading,
              maxLines: null,
              textInputAction: TextInputAction.send,
              onFieldSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: 'Escribe tu mensaje...',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 20),
              onPressed: isLoading ? null : onSend,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelChip extends ConsumerWidget {
  final String model;
  final ThemeData theme;
  const _ModelChip({required this.model, required this.theme});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: ActionChip(
        label: Text(model == AppConfig.deepseekProModel ? 'Pro' : 'Flash', style: const TextStyle(fontSize: 11)),
        onPressed: () {
          final newModel = model == AppConfig.deepseekProModel
              ? AppConfig.deepseekFlashModel
              : AppConfig.deepseekProModel;
          ref.read(chatModelProvider.notifier).state = newModel;
        },
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

