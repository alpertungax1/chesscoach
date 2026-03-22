import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/google_oauth_service.dart';

class AuthController extends StateNotifier<AsyncValue<AppProfile?>> {
  AuthController({
    required this.database,
    required this.googleOAuthService,
    required this.onAuthChanged,
  }) : super(const AsyncValue.loading()) {
    _load();
  }

  final AppDatabase database;
  final GoogleOAuthService googleOAuthService;
  final Future<void> Function() onAuthChanged;

  Future<void> _load() async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.restoreRememberedProfile();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> loginLocal({
    required String username,
    required String password,
    bool rememberMe = true,
  }) async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.loginLocal(
        username: username,
        password: password,
        rememberMe: rememberMe,
      );
      await onAuthChanged();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> registerLocal({
    required String username,
    required String password,
    String? displayName,
    bool rememberMe = true,
  }) async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.createLocalProfile(
        username: username,
        password: password,
        displayName: displayName,
        rememberMe: rememberMe,
      );
      await onAuthChanged();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> logout() async {
    final currentProfile = state.valueOrNull;
    state = const AsyncValue.loading();
    try {
      if (currentProfile?.isGoogleProfile ?? false) {
        await googleOAuthService.signOut();
      }
      await database.logout();
      await onAuthChanged();
      state = const AsyncValue.data(null);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> loginWithGoogle({bool rememberMe = true}) async {
    state = const AsyncValue.loading();
    try {
      final googleProfile = await googleOAuthService.authenticate();
      final profile = await database.loginGoogleProfile(
        email: googleProfile.email,
        displayName: googleProfile.displayName,
        rememberMe: rememberMe,
      );
      await onAuthChanged();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> updateProfile({
    required String username,
    required String displayName,
    String? email,
    String? password,
  }) async {
    final currentProfile = state.valueOrNull;
    if (currentProfile == null) {
      throw StateError('Profil oturumu bulunamadi.');
    }

    try {
      final profile = await database.updateProfile(
        profileId: currentProfile.id,
        username: username,
        displayName: displayName,
        email: email,
        password: password,
      );
      await onAuthChanged();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> refreshCurrentProfile() async {
    final profile = await database.currentProfile();
    state = AsyncValue.data(profile);
  }
}
