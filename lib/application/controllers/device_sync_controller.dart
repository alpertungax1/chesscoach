import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/device_sync_service.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';

class DeviceSyncState {
  const DeviceSyncState({
    this.savedEndpoint,
    this.lastSyncAt,
    this.lastResult,
    this.hostStatus = const DesktopSyncHostStatus(running: false, port: 8787),
    this.isSyncing = false,
    this.message,
  });

  final String? savedEndpoint;
  final DateTime? lastSyncAt;
  final DeviceSyncResult? lastResult;
  final DesktopSyncHostStatus hostStatus;
  final bool isSyncing;
  final String? message;

  DeviceSyncState copyWith({
    String? savedEndpoint,
    bool clearSavedEndpoint = false,
    DateTime? lastSyncAt,
    bool clearLastSyncAt = false,
    DeviceSyncResult? lastResult,
    bool clearLastResult = false,
    DesktopSyncHostStatus? hostStatus,
    bool? isSyncing,
    String? message,
    bool clearMessage = false,
  }) {
    return DeviceSyncState(
      savedEndpoint:
          clearSavedEndpoint ? null : savedEndpoint ?? this.savedEndpoint,
      lastSyncAt: clearLastSyncAt ? null : lastSyncAt ?? this.lastSyncAt,
      lastResult: clearLastResult ? null : lastResult ?? this.lastResult,
      hostStatus: hostStatus ?? this.hostStatus,
      isSyncing: isSyncing ?? this.isSyncing,
      message: clearMessage ? null : message ?? this.message,
    );
  }
}

class DeviceSyncController extends StateNotifier<DeviceSyncState> {
  DeviceSyncController({
    required this.database,
    required this.service,
    required this.onDataChanged,
  }) : super(
          DeviceSyncState(
            hostStatus: service.status,
          ),
        ) {
    _load();
  }

  final AppDatabase database;
  final DeviceSyncService service;
  final Future<void> Function() onDataChanged;

  Future<void> _load() async {
    final endpoint = await database.syncEndpoint();
    final lastSyncAt = await database.lastSyncAt();
    state = state.copyWith(
      savedEndpoint: endpoint,
      lastSyncAt: lastSyncAt,
      hostStatus: service.status,
      clearMessage: true,
    );
  }

  Future<void> saveEndpoint(String endpoint) async {
    final trimmed = endpoint.trim();
    await database.setSyncEndpoint(trimmed.isEmpty ? null : trimmed);
    state = state.copyWith(
      savedEndpoint: trimmed.isEmpty ? null : trimmed,
      message: trimmed.isEmpty
          ? 'Senkron adresi temizlendi.'
          : 'Senkron adresi kaydedildi.',
    );
  }

  bool _hostBootstrapStarted = false;

  /// Starts the desktop sync host once; avoids rebuild loops from state thrash.
  Future<void> ensureDesktopHost() async {
    if (!isDesktopPlatform || _hostBootstrapStarted) {
      return;
    }
    _hostBootstrapStarted = true;
    final hostStatus = await service.ensureDesktopHost(database);
    final previous = state.hostStatus;
    final changed = previous.running != hostStatus.running ||
        previous.port != hostStatus.port ||
        previous.token != hostStatus.token ||
        previous.error != hostStatus.error;
    if (changed) {
      state = state.copyWith(hostStatus: hostStatus);
    }
  }

  Future<void> syncNow({String? endpoint}) async {
    final target = endpoint?.trim().isNotEmpty == true
        ? endpoint!.trim()
        : state.savedEndpoint?.trim().isNotEmpty == true
            ? state.savedEndpoint!.trim()
            : isMobilePlatform
                ? service.defaultMobileEndpoint()
                : service.status.localUrl;
    state = state.copyWith(isSyncing: true, clearMessage: true);
    try {
      final result = await service.syncFromEndpoint(database, endpoint: target);
      await onDataChanged();
      state = state.copyWith(
        isSyncing: false,
        lastResult: result,
        lastSyncAt: result.completedAt,
        savedEndpoint: target,
        message:
            '${result.importedGames} yeni oyun, ${result.updatedGames} guncel oyun, ${result.importedMemories} yeni egitim kaydi ve ${result.updatedMemories} guncel egitim kaydi esitlendi.',
      );
    } catch (error) {
      state = state.copyWith(
        isSyncing: false,
        message: error.toString(),
      );
      rethrow;
    }
  }

  Future<String?> syncAfterGoogleLogin() async {
    if (!isMobilePlatform) {
      return null;
    }
    final hasSavedEndpoint = state.savedEndpoint?.trim().isNotEmpty == true;
    try {
      await syncNow();
      return state.message ??
          'Google girisi tamamlandi ve masaustu verileri bu cihaza esitlendi.';
    } catch (_) {
      if (hasSavedEndpoint) {
        return 'Google girisi tamamlandi ancak kayitli masaustu adresine ulasilamadi. Ayar > Cihaz senkronu bolumunden adresi kontrol edip Simdi esitle ile tekrar deneyin.';
      }
      return 'Google girisi tamamlandi. Oyunlari geri getirmek icin Ayar > Cihaz senkronu bolumunde masaustu adresini girip Simdi esitle butonunu kullanin.';
    }
  }
}
