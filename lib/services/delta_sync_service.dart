import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database_helper.dart';
import 'app_feedback.dart';

class DeltaSyncService {
  DeltaSyncService._();

  static final DeltaSyncService instance = DeltaSyncService._();
  static const _announcementUnreadKey = 'announcement_unread';

  final ValueNotifier<bool> syncing = ValueNotifier<bool>(false);
  final ValueNotifier<bool> showBlockingOverlay = ValueNotifier<bool>(false);
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  Future<RemoteSyncResult>? _activeSync;

  Future<bool> hasUnreadAnnouncements() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_announcementUnreadKey) ?? false;
  }

  Future<void> markAnnouncementsRead() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_announcementUnreadKey, false);
  }

  Future<RemoteSyncResult> autoSync() async {
    try {
      return await _sync(notifyNoChanges: false, notifyErrors: true);
    } catch (_) {
      return const RemoteSyncResult(changedRows: 0, version: 0, summary: '');
    }
  }

  void enableBlockingOverlay() {
    showBlockingOverlay.value = syncing.value;
  }

  Future<RemoteSyncResult> syncFromPull() async {
    showBlockingOverlay.value = true;
    try {
      return await _sync(notifyNoChanges: true, notifyErrors: true);
    } catch (_) {
      return const RemoteSyncResult(changedRows: 0, version: 0, summary: '');
    }
  }

  Future<RemoteSyncResult> _sync({
    required bool notifyNoChanges,
    required bool notifyErrors,
  }) {
    final activeSync = _activeSync;
    if (activeSync != null) return activeSync;

    final sync = _performSync(
      notifyNoChanges: notifyNoChanges,
      notifyErrors: notifyErrors,
    );
    _activeSync = sync;
    sync.then<void>(
      (_) {
        if (identical(_activeSync, sync)) _activeSync = null;
      },
      onError: (_) {
        if (identical(_activeSync, sync)) _activeSync = null;
      },
    );
    return sync;
  }

  Future<RemoteSyncResult> _performSync({
    required bool notifyNoChanges,
    required bool notifyErrors,
  }) async {
    syncing.value = true;
    try {
      final result = await DatabaseHelper.instance.syncRemoteChanges();
      if (result.changedRows > 0) {
        if (result.announcementChangedRows > 0) {
          final preferences = await SharedPreferences.getInstance();
          await preferences.setBool(_announcementUnreadKey, true);
        }
        revision.value++;
        AppFeedback.show('${result.summary} (${result.changedRows} nabago)');
      } else if (notifyNoChanges) {
        AppFeedback.show('Walang pagbabago. Nasa pinakabagong bersyon ka na.');
      }
      return result;
    } catch (error) {
      if (notifyErrors && _shouldNotifyError(error)) {
        AppFeedback.show('Hindi ma-sync ang update: $error');
      }
      rethrow;
    } finally {
      syncing.value = false;
      if (showBlockingOverlay.value) {
        showBlockingOverlay.value = false;
      }
    }
  }

  bool _shouldNotifyError(Object error) {
    final code = error.toString().toLowerCase();
    return !code.contains('network-request-failed') &&
        !code.contains('unavailable') &&
        !code.contains('unsupported-platform');
  }
}
