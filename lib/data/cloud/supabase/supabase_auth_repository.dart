import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/user.dart';
import '../../../domain/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _supabase;
  final AppLogger _logger;
  StreamSubscription<AuthState>? _authSubscription;
  final StreamController<AppUser?> _authStateController =
      StreamController<AppUser?>.broadcast();

  AppUser? _currentUser;

  SupabaseAuthRepository(this._supabase, this._logger) {
    _init();
  }

  void _init() {
    // Listen to auth state changes
    _authSubscription = _supabase.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session != null) {
        _loadUserProfile(session.user.id).then((user) {
          _currentUser = user;
          _authStateController.add(user);
        });
      } else {
        _currentUser = null;
        _authStateController.add(null);
      }
    });

    // Initialize from existing session
    final currentSession = _supabase.auth.currentSession;
    if (currentSession != null) {
      _loadUserProfile(currentSession.user.id).then((user) {
        _currentUser = user;
        _authStateController.add(user);
      });
    }
  }

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> get authStateChanges => _authStateController.stream;

  @override
  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {'display_name': displayName},
      );

      if (response.user == null) {
        throw Exception('Sign up failed: no user returned');
      }

      // Profile is auto-created by DB trigger
      final user = await _loadUserProfile(response.user!.id);
      _currentUser = user;
      _authStateController.add(user);
      return user;
    } catch (e) {
      _logger.e('Sign up failed', e);
      rethrow;
    }
  }

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Sign in failed');
      }

      final user = await _loadUserProfile(response.user!.id);
      _currentUser = user;
      _authStateController.add(user);
      return user;
    } catch (e) {
      _logger.e('Sign in failed', e);
      rethrow;
    }
  }

  @override
  Future<void> sendMagicLink({required String email}) async {
    await _supabase.auth.signInWithOtp(email: email);
  }

  @override
  Future<void> signOut() async {
    await _supabase.auth.signOut();
    _currentUser = null;
    _authStateController.add(null);
  }

  @override
  Future<AppUser> updateProfile({
    String? displayName,
    String? phone,
    String? avatarUrl,
    String? preferredLanguage,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated');

    final updates = <String, dynamic>{};
    if (displayName != null) updates['display_name'] = displayName;
    if (phone != null) updates['phone'] = phone;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    if (preferredLanguage != null) updates['preferred_language'] = preferredLanguage;

    await _supabase
        .from('profiles')
        .update(updates)
        .eq('id', userId);

    final user = await _loadUserProfile(userId);
    _currentUser = user;
    return user;
  }

  @override
  Future<void> deleteAccount() async {
    // This requires admin privileges or a server-side function
    // For now, just sign out
    await signOut();
  }

  Future<AppUser> _loadUserProfile(String userId) async {
    final data = await _supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    final email = _supabase.auth.currentUser?.email ?? '';

    return AppUser(
      id: data['id'] as String,
      email: email,
      displayName: data['display_name'] as String? ?? '',
      phone: data['phone'] as String?,
      avatarUrl: data['avatar_url'] as String?,
      preferredLanguage: data['preferred_language'] as String? ?? 'es',
      createdAt: data['created_at'] != null
          ? DateTime.parse(data['created_at'] as String)
          : null,
      updatedAt: data['updated_at'] != null
          ? DateTime.parse(data['updated_at'] as String)
          : null,
    );
  }

  void dispose() {
    _authSubscription?.cancel();
    _authStateController.close();
  }
}
