import '../entities/user.dart';

abstract class AuthRepository {
  /// Get the current authenticated user.
  AppUser? get currentUser;

  /// Stream of auth state changes (logged in / logged out).
  Stream<AppUser?> get authStateChanges;

  /// Sign up with email and password.
  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  });

  /// Sign in with email and password.
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  });

  /// Send magic link for passwordless sign-in.
  Future<void> sendMagicLink({required String email});

  /// Sign out the current user.
  Future<void> signOut();

  /// Update the user's profile.
  Future<AppUser> updateProfile({
    String? displayName,
    String? phone,
    String? avatarUrl,
    String? preferredLanguage,
  });

  /// Delete the user's account.
  Future<void> deleteAccount();
}
