import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class AuthController extends StateNotifier<AsyncValue<AppProfile?>> {
  AuthController({
    required this.database,
    required this.onAuthChanged,
  }) : super(const AsyncValue.loading()) {
    _load();
  }

  final AppDatabase database;
  final Future<void> Function() onAuthChanged;

  Future<void> _load() async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.currentProfile();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> loginLocal({
    required String username,
    required String password,
  }) async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.loginLocal(
        username: username,
        password: password,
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
  }) async {
    state = const AsyncValue.loading();
    try {
      final profile = await database.createLocalProfile(
        username: username,
        password: password,
        displayName: displayName,
      );
      await onAuthChanged();
      state = AsyncValue.data(profile);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> logout() async {
    state = const AsyncValue.loading();
    try {
      await database.logout();
      await onAuthChanged();
      state = const AsyncValue.data(null);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> loginWithGoogle() async {
    state = AsyncValue.error(
      StateError(
        'Google girisi icin OAuth istemci bilgileri henuz yapilandirilmadi.',
      ),
      StackTrace.current,
    );
  }
}
