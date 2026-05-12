import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../domain/repositories/grouping_repository.dart';
import '../../providers/grouping_providers.dart';

class JoinGroupingScreen extends ConsumerStatefulWidget {
  const JoinGroupingScreen({super.key});

  @override
  ConsumerState<JoinGroupingScreen> createState() => _JoinGroupingScreenState();
}

class _JoinGroupingScreenState extends ConsumerState<JoinGroupingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _isJoining = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleJoin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isJoining = true);
    try {
      final repo = sl<GroupingRepository>();
      await repo.joinGrouping(_codeController.text.trim());
      ref.invalidate(groupingListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Solicitud enviada. Espera aprobación del administrador.')),
        );
        context.go('/groupings');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_getErrorMessage(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  String _getErrorMessage(String error) {
    if (error.contains('Invalid invitation code')) {
      return 'Código de invitación inválido. Verificalo e intenta de nuevo.';
    }
    return 'Error al unirse. Verifica el código.';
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
        title: const Text('Unirse a Agrupación'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.link, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Unirse con Código',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ingresa el código de invitación que te compartió el administrador de la agrupación.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 32),

            TextFormField(
              controller: _codeController,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.characters,
              onFieldSubmitted: (_) => _handleJoin(),
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                hintText: 'Ej: ABC123',
                prefixIcon: Icon(Icons.vpn_key),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa el código de invitación';
                }
                if (value.trim().length < 4) {
                  return 'El código debe tener al menos 4 caracteres';
                }
                return null;
              },
            ),
            const SizedBox(height: 32),

            ElevatedButton(
              onPressed: _isJoining ? null : _handleJoin,
              child: _isJoining
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Unirse'),
            ),
          ],
        ),
      ),
    );
  }
}

