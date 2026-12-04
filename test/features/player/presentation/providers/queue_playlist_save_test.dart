import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:songloft_flutter/features/auth/domain/auth_state.dart';
import 'package:songloft_flutter/features/auth/presentation/providers/auth_provider.dart';
import 'package:songloft_flutter/features/player/presentation/providers/queue_playlist_save_provider.dart';
import 'package:songloft_flutter/features/playlist/data/playlist_api.dart';
import 'package:songloft_flutter/features/playlist/presentation/providers/playlist_provider.dart';
import 'package:songloft_flutter/shared/models/song.dart';

void main() {
  test(
    'retry reuses the created playlist and resumes at the unacknowledged batch',
    () async {
      final dio = Dio();
      final stored = <int>{};
      final batches = <List<int>>[];
      var creates = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final path = options.path;
            if (path.endsWith('/playlists') && options.method == 'POST') {
              creates++;
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {'id': 7, 'name': 'Queue'},
                ),
              );
            } else if (path.endsWith('/playlists/7/songs') &&
                options.method == 'POST') {
              final ids = List<int>.from(
                (options.data as Map)['song_ids'] as List,
              );
              batches.add(ids);
              final before = stored.length;
              stored.addAll(ids);
              if (batches.length == 2) {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.receiveTimeout,
                  ),
                );
              } else {
                handler.resolve(
                  Response<Map<String, dynamic>>(
                    requestOptions: options,
                    data: {'added': stored.length - before},
                  ),
                );
              }
            } else if (path.endsWith('/playlists/7/song-ids')) {
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {'ids': stored.toList()},
                ),
              );
            } else {
              handler.reject(DioException(requestOptions: options));
            }
          },
        ),
      );
      final container = ProviderContainer(
        overrides: [
          isAuthenticatedProvider.overrideWithValue(true),
          authStatusProvider.overrideWithValue(AuthStatus.authenticated),
          playlistApiProvider.overrideWithValue(PlaylistApi(dio)),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(dio.close);

      final songs = List.generate(
        1001,
        (index) => Song.fromJson({
          'id': index + 1,
          'type': 'local',
          'title': 'Track ${index + 1}',
        }),
      );
      final saver = container.read(queuePlaylistSaveProvider.notifier);
      final first = await saver.save(
        name: 'Queue',
        songs: songs,
        session: saver.session,
      );
      expect(first?.status, QueueSaveStatus.retry);
      expect(container.read(queuePlaylistSaveProvider).canRetry, isTrue);
      final second =
          await container.read(queuePlaylistSaveProvider.notifier).save();
      expect(second, (status: QueueSaveStatus.saved, added: 1001, skipped: 0));
      expect(creates, 1);
      expect(batches.map((batch) => batch.first), [1, 501, 501, 1001]);
      expect(stored.toList(), songs.map((song) => song.id));
    },
  );

  test(
    'retry resends the same creation request after a lost response',
    () async {
      final dio = Dio();
      final requestIds = <String>[];
      final stored = <int>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.method == 'POST' &&
                options.path.endsWith('/playlists')) {
              requestIds.add((options.data as Map)['request_id'] as String);
              if (requestIds.length == 1) {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.receiveTimeout,
                  ),
                );
                return;
              }
              handler.resolve(
                Response(requestOptions: options, data: {'id': 7}),
              );
            } else if (options.method == 'POST' &&
                options.path.endsWith('/playlists/7/songs')) {
              stored.addAll(
                List<int>.from((options.data as Map)['song_ids'] as List),
              );
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {'added': stored.length},
                ),
              );
            } else {
              expect(options.path, endsWith('/playlists/7/song-ids'));
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {'ids': stored},
                ),
              );
            }
          },
        ),
      );
      final container = ProviderContainer(
        overrides: [
          isAuthenticatedProvider.overrideWithValue(true),
          authStatusProvider.overrideWithValue(AuthStatus.authenticated),
          playlistApiProvider.overrideWithValue(PlaylistApi(dio)),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(dio.close);
      final saver = container.read(queuePlaylistSaveProvider.notifier);
      final first = await saver.save(
        name: 'Queue',
        songs: [
          Song.fromJson({'id': 1, 'type': 'local', 'title': 'Track'}),
        ],
      );
      expect(first?.status, QueueSaveStatus.retry);
      expect(container.read(queuePlaylistSaveProvider).canRetry, isTrue);
      expect(await saver.save(), (
        status: QueueSaveStatus.saved,
        added: 1,
        skipped: 0,
      ));
      expect(requestIds, [isNotEmpty, requestIds.first]);
      expect(stored, [1]);
    },
  );
}
