import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../config/constants.dart';
import '../../../../core/network/base_url_provider.dart';
import '../../../../shared/models/song.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../playlist/data/playlist_api.dart';
import '../../../playlist/domain/playlist.dart';
import '../../../playlist/presentation/providers/playlist_provider.dart';

typedef QueueSaveResult = ({QueueSaveStatus status, int added, int skipped});

enum QueueSaveStatus { saved, retry, failed }

class QueuePlaylistSaveState {
  final bool saving;
  final bool canRetry;

  const QueuePlaylistSaveState({this.saving = false, this.canRetry = false});
}

class _QueueDraft {
  final String name;
  final String type;
  final String requestId;
  final List<int> ids;
  final int originalCount;
  Playlist? playlist;
  int offset = 0;
  int added = 0;

  _QueueDraft({
    required this.name,
    required this.type,
    required this.requestId,
    required this.ids,
    required this.originalCount,
  });
}

final queuePlaylistSaveProvider =
    NotifierProvider<QueuePlaylistSave, QueuePlaylistSaveState>(
      QueuePlaylistSave.new,
    );

class QueuePlaylistSave extends Notifier<QueuePlaylistSaveState> {
  static const _batchSize = 500;
  CancelToken _session = CancelToken();
  _QueueDraft? _draft;

  @override
  QueuePlaylistSaveState build() {
    ref.listen(baseUrlProvider, (_, _) => _reset());
    ref.listen(authStatusProvider, (_, _) => _reset());
    ref.onDispose(() => _session.cancel());
    return const QueuePlaylistSaveState();
  }

  void _reset() {
    _session.cancel();
    _session = CancelToken();
    _draft = null;
    state = const QueuePlaylistSaveState();
  }

  CancelToken get session => _session;

  void cancelRetry() {
    if (state.saving) return;
    _draft = null;
    state = const QueuePlaylistSaveState();
  }

  Future<QueueSaveResult?> save({
    String? name,
    List<Song>? songs,
    CancelToken? session,
  }) async {
    if (state.saving ||
        !ref.read(isAuthenticatedProvider) ||
        (session != null && !identical(session, _session))) {
      return null;
    }

    final retry = _draft != null;
    if (retry && name != null) return null;
    if (!retry && (name == null || songs == null || songs.isEmpty)) return null;
    final token = _session;
    bool isCurrent() => identical(token, _session) && !token.isCancelled;

    final api = PlaylistApi(
      ref.read(playlistApiProvider).dio,
      cancelToken: token,
    );
    state = QueuePlaylistSaveState(saving: true, canRetry: retry);
    try {
      var draft = _draft;
      if (draft == null) {
        final queue = songs!;
        final ids =
            {
              for (final song in queue)
                if (song.id > 0) song.id,
            }.toList();
        final type =
            queue.first.type == AppConstants.songTypeRadio ? 'radio' : 'normal';
        final random = Random.secure();
        final requestId =
            List.generate(
              16,
              (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
            ).join();
        draft = _QueueDraft(
          name: name!,
          type: type,
          requestId: requestId,
          ids: ids,
          originalCount: queue.length,
        );
        _draft = draft;
      }
      var playlist = draft.playlist;
      if (playlist == null) {
        playlist = await api.createPlaylist(
          type: draft.type,
          name: draft.name,
          requestId: draft.requestId,
        );
        if (!isCurrent()) return null;
        if (playlist.id <= 0) throw StateError('Missing created playlist ID');
        draft.playlist = playlist;
      }
      while (draft.offset < draft.ids.length) {
        final end = (draft.offset + _batchSize).clamp(0, draft.ids.length);
        final batch = draft.ids.sublist(draft.offset, end);
        final result = await api.addSongsToPlaylist(playlist.id, batch);
        if (!isCurrent()) return null;
        draft.offset = end;
        draft.added += result.added;
      }

      var added = draft.added;
      if (retry) {
        final stored = (await api.getPlaylistSongIds(playlist.id)).toSet();
        if (!isCurrent()) return null;
        added = draft.ids.where(stored.contains).length;
      }
      _draft = null;
      return (
        status: QueueSaveStatus.saved,
        added: added,
        skipped: draft.originalCount - added,
      );
    } catch (error) {
      if (!isCurrent()) return null;
      final status = error is DioException ? error.response?.statusCode : null;
      if (_draft?.playlist == null &&
          status != null &&
          status >= 400 &&
          status < 500 &&
          status != 408 &&
          status != 429) {
        _draft = null;
      }
      return (
        status: _draft == null ? QueueSaveStatus.failed : QueueSaveStatus.retry,
        added: 0,
        skipped: 0,
      );
    } finally {
      if (isCurrent()) {
        state = QueuePlaylistSaveState(canRetry: _draft != null);
        ref.invalidate(playlistListProvider);
      }
    }
  }
}
