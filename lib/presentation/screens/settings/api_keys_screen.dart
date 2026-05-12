import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _apiKeyProviders = ['deepgram', 'gladia', 'assemblyai'];
const _providerLabels = {
  'deepgram': 'Deepgram',
  'gladia': 'Gladia',
  'assemblyai': 'AssemblyAI',
};
const _providerDocs = {
  'deepgram': 'https://console.deepgram.com/signup',
  'gladia': 'https://app.gladia.io/auth/signup',
  'assemblyai': 'https://www.assemblyai.com/dashboard/signup',
};

final apiKeysProvider = FutureProvider<Map<String, String?>>((ref) async {
  final storage = const FlutterSecureStorage();
  final keys = <String, String?>{};
  for (final provider in _apiKeyProviders) {
    keys[provider] = await storage.read(key: 'api_key_$provider');
  }
  return keys;
});

class ApiKeysScreen extends ConsumerStatefulWidget {
  const ApiKeysScreen({super.key});

  @override
  ConsumerState<ApiKeysScreen> createState() => _ApiKeysScreenState();
}

class _ApiKeysScreenState extends ConsumerState<ApiKeysScreen> {
  final _storage = const FlutterSecureStorage();
  final _controllers = <String, TextEditingController>{};
  final _visibilities = <String, bool>{};

  @override
  void initState() {
    super.initState();
    for (final p in _apiKeyProviders) {
      _controllers[p] = TextEditingController();
      _visibilities[p] = false;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) c.dispose();
    super.dispose();
  }

  Future<void> _saveKey(String provider) async {
    final key = _controllers[provider]?.text.trim() ?? '';
    if (key.isEmpty) {
      await _storage.delete(key: 'api_key_$provider');
    } else {
      await _storage.write(key: 'api_key_$provider', value: key);
    }
    ref.invalidate(apiKeysProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Clave ${_providerLabels[provider]} ${key.isEmpty ? "eliminada" : "guardada"}')),
      );
    }
  }

  Future<void> _testKey(String provider) async {
    final key = _controllers[provider]?.text.trim() ?? '';
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ingresa una clave primero')));
      return;
    }
    setState(() {});
    try {
      // Simple validation: try a lightweight API call
      bool valid = false;
      switch (provider) {
        case 'deepgram':
          final resp = await _testDeepgram(key);
          valid = resp;
          break;
        case 'gladia':
          final resp = await _testGladia(key);
          valid = resp;
          break;
        case 'assemblyai':
          final resp = await _testAssemblyAI(key);
          valid = resp;
          break;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(valid ? 'Clave válida' : 'Clave inválida'),
              backgroundColor: valid ? Colors.green : Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<bool> _testDeepgram(String key) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('https://api.deepgram.com/v1/projects'));
      req.headers.set('Authorization', 'Token $key');
      final resp = await req.close();
      return resp.statusCode == 200;
    } finally {
      client.close();
    }
  }

  Future<bool> _testGladia(String key) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('https://api.gladia.io/v2/transcription'));
      req.headers.set('content-type', 'application/json');
      req.headers.set('x-gladia-key', key);
      req.write('{"audio_url": ""}');
      final resp = await req.close();
      return resp.statusCode != 401;
    } finally {
      client.close();
    }
  }

  Future<bool> _testAssemblyAI(String key) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('https://api.assemblyai.com/v2/transcript'));
      req.headers.set('authorization', key);
      req.headers.set('content-type', 'application/json');
      req.write('{"audio_url": ""}');
      final resp = await req.close();
      return resp.statusCode != 401;
    } finally {
      client.close();
    }
  }

  void _showGuide() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cómo obtener tu API Key?'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _guideSection('Deepgram', '1. Ve a console.deepgram.com\n2. Creá una cuenta (\$200 crédito inicial)\n3. Proyecto → API Key → Copiar'),
              const Divider(),
              _guideSection('Gladia', '1. Ve a app.gladia.io\n2. Registrate (10h gratis)\n3. Dashboard → API Keys → Copiar'),
              const Divider(),
              _guideSection('AssemblyAI', '1. Ve a assemblyai.com\n2. Creá cuenta (100h gratis/mes)\n3. Dashboard → API Key → Copiar'),
              const Divider(),
              _guideSection('OpenRouter', '1. Ve a openrouter.ai\n2. Registrate → API Keys\n3. Usala en el Chat IA (modo BYO-API)'),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  Widget _guideSection(String title, String steps) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(steps, style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('API Keys'),
        actions: [
          IconButton(icon: const Icon(Icons.help_outline), onPressed: _showGuide),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Configura tus claves de API para transcripción de audio.\nLas claves se almacenan encriptadas en el dispositivo.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 24),
          ..._apiKeyProviders.map((p) => _ProviderCard(
            provider: p,
            label: _providerLabels[p]!,
            docsUrl: _providerDocs[p]!,
            controller: _controllers[p]!,
            obscure: !(_visibilities[p] ?? false),
            onToggleVisibility: () => setState(() => _visibilities[p] = !(_visibilities[p] ?? false)),
            onSave: () => _saveKey(p),
            onTest: () => _testKey(p),
            theme: theme,
          )),
        ],
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  final String provider;
  final String label;
  final String docsUrl;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggleVisibility;
  final VoidCallback onSave;
  final VoidCallback onTest;
  final ThemeData theme;

  const _ProviderCard({
    required this.provider,
    required this.label,
    required this.docsUrl,
    required this.controller,
    required this.obscure,
    required this.onToggleVisibility,
    required this.onSave,
    required this.onTest,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_providerIcon(provider), color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const Spacer(),
                GestureDetector(
                  onTap: () => _openDocs(context, docsUrl),
                  child: const Icon(Icons.help_outline, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: controller,
              obscureText: obscure,
              decoration: InputDecoration(
                hintText: 'Ingresa tu API key...',
                isDense: true,
                suffixIcon: IconButton(
                  icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, size: 18),
                  onPressed: onToggleVisibility,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Guardar'),
                    onPressed: onSave,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.wifi_tethering, size: 16),
                    label: const Text('Probar'),
                    onPressed: onTest,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _providerIcon(String p) {
    switch (p) {
      case 'deepgram': return Icons.mic;
      case 'gladia': return Icons.translate;
      case 'assemblyai': return Icons.psychology;
      default: return Icons.key;
    }
  }

  void _openDocs(BuildContext context, String url) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Abre $url en tu navegador')),
    );
  }
}

