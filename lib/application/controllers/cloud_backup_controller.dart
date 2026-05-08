import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/google_drive_cloud_sync_service.dart';
import 'package:chesscoach/domain/services/google_oauth_service.dart';

class CloudBackupState {
  const CloudBackupState({
    this.lastMessage,
    this.isWorking = false,
    this.lastSyncedAt,
  });

  final String? lastMessage;
  final bool isWorking;
  final DateTime? lastSyncedAt;

  CloudBackupState copyWith({
    String? lastMessage,
    bool clearLastMessage = false,
    bool? isWorking,
    DateTime? lastSyncedAt,
  }) {
    return CloudBackupState(
      lastMessage: clearLastMessage ? null : lastMessage ?? this.lastMessage,
      isWorking: isWorking ?? this.isWorking,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

class CloudRestoreOutcome {
  const CloudRestoreOutcome({
    required this.message,
    required this.restored,
    required this.backupFound,
  });

  final String message;
  final bool restored;
  final bool backupFound;
}

class CloudBackupController extends StateNotifier<CloudBackupState> {
  CloudBackupController({
    required this.database,
    required this.oauthService,
    required this.cloudSyncService,
    required this.onDataChanged,
  }) : super(const CloudBackupState());

  final AppDatabase database;
  final GoogleOAuthService oauthService;
  final GoogleDriveCloudSyncService cloudSyncService;
  final Future<void> Function() onDataChanged;

  Future<CloudRestoreOutcome> restoreAfterGoogleLogin() async {
    state = state.copyWith(isWorking: true, clearLastMessage: true);
    try {
      final profile = await database.currentProfile();
      if (profile == null || !profile.isGoogleProfile) {
        return const CloudRestoreOutcome(
          message: 'Bulut geri yukleme icin etkin Google profili bulunamadi.',
          restored: false,
          backupFound: false,
        );
      }

      final bundle = await cloudSyncService.downloadBundle(
        oauthService,
        promptIfNecessary: true,
      );
      if (bundle == null) {
        final message =
            'Google girisi tamamlandi ancak bulutta oyun yedegi bulunamadi.';
        state = state.copyWith(
          isWorking: false,
          lastMessage: message,
        );
        return const CloudRestoreOutcome(
          message: 'Google girisi tamamlandi ancak bulutta oyun yedegi bulunamadi.',
          restored: false,
          backupFound: false,
        );
      }

      final result = await database.importDeviceSyncBundle(
        bundle,
        endpoint: 'google-drive',
      );
      await onDataChanged();
      final message =
          '${result.importedGames} yeni oyun, ${result.updatedGames} guncel oyun ve ${result.importedMemories} yeni egitim kaydi buluttan geri yuklendi.';
      state = state.copyWith(
        isWorking: false,
        lastMessage: message,
        lastSyncedAt: result.completedAt,
      );
      return CloudRestoreOutcome(
        message: message,
        restored: true,
        backupFound: true,
      );
    } catch (error) {
      final message =
          'Google bulut geri yuklemesi basarisiz oldu: ${error.toString().replaceFirst('Bad state: ', '')}';
      state = state.copyWith(
        isWorking: false,
        lastMessage: message,
      );
      return CloudRestoreOutcome(
        message: message,
        restored: false,
        backupFound: true,
      );
    }
  }

  Future<String> backupNow() async {
    final message = await _uploadCurrentProfileBundle(silent: false);
    return message ??
        'Buluta yedeklenecek oyun veya egitim kaydi bulunamadi.';
  }

  Future<void> backupNowSilently() async {
    await _uploadCurrentProfileBundle(silent: true);
  }

  Future<String?> _uploadCurrentProfileBundle({required bool silent}) async {
    try {
      final profile = await database.currentProfile();
      if (profile == null || !profile.isGoogleProfile) {
        const message = 'Bulut yedek icin etkin Google profili bulunamadi.';
        if (!silent) {
          state = state.copyWith(lastMessage: message);
        }
        return silent ? null : message;
      }
      final bundle = await database.exportActiveProfileBundle();
      if (bundle == null || !_hasMeaningfulBackupContent(bundle)) {
        const message = 'Buluta yedeklenecek oyun veya egitim kaydi bulunamadi.';
        if (!silent) {
          state = state.copyWith(lastMessage: message);
        }
        return silent ? null : message;
      }
      if (!silent) {
        state = state.copyWith(isWorking: true, clearLastMessage: true);
      }
      final result = await cloudSyncService.uploadBundle(oauthService, bundle);
      if (result == null) {
        const message = 'Google Drive yetkisi alinamadi.';
        if (!silent) {
          state = state.copyWith(
            isWorking: false,
            lastMessage: message,
          );
        }
        return silent ? null : message;
      }
      final message = result.created
          ? 'Google Drive bulut yedegi olusturuldu.'
          : 'Google Drive bulut yedegi guncellendi.';
      state = state.copyWith(
        isWorking: false,
        lastSyncedAt: result.completedAt,
        lastMessage: message,
      );
      return message;
    } catch (_) {
      if (!silent) {
        const message = 'Google Drive bulut yedegi olusturulamadi.';
        state = state.copyWith(
          isWorking: false,
          lastMessage: message,
        );
        return message;
      }
    }
    return null;
  }

  bool _hasMeaningfulBackupContent(DeviceSyncBundle bundle) {
    return bundle.games.isNotEmpty ||
        bundle.memories.isNotEmpty ||
        bundle.profile.puzzleScore != 1200;
  }
}
