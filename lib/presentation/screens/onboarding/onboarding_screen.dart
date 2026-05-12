import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _pages = [
    _OnboardingPage(
      icon: Icons.auto_awesome,
      title: 'Bienvenido a\nServicio Bahá\'í',
      desc: 'La herramienta para gestionar actividades comunitarias,\n'
          'mantener un diario personal de servicio y\n'
          'reflexionar con ayuda de IA.',
      color: Color(0xFF2E5C4E),
    ),
    _OnboardingPage(
      icon: Icons.groups,
      title: 'Agrupaciones',
      desc: 'Creá o unite a una agrupación para registrar\n'
          'visitas, campañas y actividades con tu\n'
          'comunidad local.',
      color: Color(0xFFD4A843),
    ),
    _OnboardingPage(
      icon: Icons.book,
      title: 'Diario Personal',
      desc: 'Escribí tus reflexiones con markdown,\n'
          'grabá audios y mantené todo encriptado\n'
          'de extremo a extremo.',
      color: Color(0xFF3A7CA5),
    ),
    _OnboardingPage(
      icon: Icons.chat,
      title: 'Chat con IA',
      desc: 'Conversá con tus datos usando Mistral AI.\n'
          'Activá la búsqueda RAG para obtener\n'
          'respuestas basadas en tu diario y actividades.',
      color: Color(0xFF4CAF84),
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await const FlutterSecureStorage()
        .write(key: 'onboarding_complete', value: 'true');
    if (mounted) context.go('/groupings');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topRight,
              child: TextButton(
                onPressed: _finish,
                child: Text('Saltar', style: TextStyle(color: Colors.grey.shade600)),
              ),
            ),
            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentPage = i),
                children: _pages.map((p) => _buildPage(p)).toList(),
              ),
            ),
            // Dots + button
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == i
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_currentPage < _pages.length - 1) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        } else {
                          _finish();
                        }
                      },
                      child: Text(_currentPage < _pages.length - 1 ? 'Siguiente' : 'Comenzar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage(_OnboardingPage page) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: page.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(page.icon, size: 48, color: page.color),
          ),
          const SizedBox(height: 32),
          Text(page.title, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: page.color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Text(page.desc, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}

class _OnboardingPage {
  final IconData icon;
  final String title;
  final String desc;
  final Color color;
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.desc,
    required this.color,
  });
}

