import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/billing/top_up_repository.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        children: [
          // ── Profile ──
          _SectionHeader(title: 'Perfil'),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: const Text('Nombre'),
            subtitle: const Text('Usuario'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.email),
            title: const Text('Correo electrónico'),
            subtitle: const Text('usuario@ejemplo.com'),
          ),
          const Divider(),

          // ── API Keys ──
          _SectionHeader(title: 'APIs y Transcripción'),
          ListTile(
            leading: const Icon(Icons.key),
            title: const Text('API Keys'),
            subtitle: const Text('Deepgram, OpenRouter, AssemblyAI...'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/api-keys'),
          ),
          const Divider(),

          // ── AI / RAG ──
          _SectionHeader(title: 'IA y Privacidad'),
          ListTile(
            leading: const Icon(Icons.security),
            title: const Text('Consentimiento RAG'),
            subtitle: const Text('Datos indexables para IA'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/consent'),
          ),
          const Divider(),
          const Divider(),

          // ── Billing ──
          _SectionHeader(title: 'Saldo y Pagos'),
          Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<(double, String)?>(
                future: sl<TopUpRepository>().getBalance(),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  final balance = data?.$1 ?? 0.0;
                  return ListTile(
                    leading: const Icon(Icons.account_balance_wallet),
                    title: Text('Saldo IA', style: Theme.of(context).textTheme.titleMedium),
                    subtitle: Text('\$${balance.toStringAsFixed(4)} USD'),
                    trailing: ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Recargar'),
                      onPressed: () => context.go('/settings/topup'),
                    ),
                  );
                },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.receipt),
            title: const Text('Historial de consumo'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const Divider(),

          // ── Sync ──
          _SectionHeader(title: 'Sincronización'),
          ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Estado'),
            subtitle: const Text('Sincronizado'),
            trailing: const Icon(Icons.check_circle, color: Colors.green),
          ),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Google Sheets'),
            subtitle: const Text('Exportar/Importar datos'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const Divider(),

          // ── Appearance ──
          _SectionHeader(title: 'Apariencia'),
          ListTile(
            leading: const Icon(Icons.dark_mode),
            title: const Text('Tema'),
            subtitle: const Text('Sistema'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          const Divider(),

          // ── Account ──
          _SectionHeader(title: 'Cuenta'),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Cerrar sesión', style: TextStyle(color: Colors.red)),
            onTap: () {},
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
