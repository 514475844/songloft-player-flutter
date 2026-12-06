import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:songloft_flutter/features/library/presentation/providers/favorite_provider.dart';
import 'package:songloft_flutter/features/library/presentation/widgets/song_category_link.dart';
import 'package:songloft_flutter/features/library/presentation/widgets/song_list_tile.dart';
import 'package:songloft_flutter/l10n/app_localizations.dart';
import 'package:songloft_flutter/shared/models/song.dart';

Song _localSong() => Song(
  id: 1,
  type: 'local',
  title: '测试本地歌曲',
  artist: '艺术家',
  album: '专辑',
  duration: 200,
  filePath: 'music/test.mp3',
  addedAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<void> _pump(
  WidgetTester tester,
  double width, {
  VoidCallback? onPlayNext,
  VoidCallback? onPlay,
  Locale locale = const Locale('zh'),
  bool selectionMode = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        isSongFavoritedProvider.overrideWith((ref, id) => false),
        isRadioFavoritedProvider.overrideWith((ref, id) => false),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: SongListTile(
                song: _localSong(),
                index: 0,
                onEdit: () {},
                onTap: onPlay ?? () {},
                onPlayNext: onPlayNext,
                isSelectionMode: selectionMode,
                onDelete: () {},
                onAddToPlaylist: () {},
                onManageTags: () {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('player metadata opens above the player and returns to it', (
    tester,
  ) async {
    final song = _localSong();
    final router = GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) => Scaffold(body: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const Text('Library'),
            ),
            GoRoute(
              path: '/library/categories/:field',
              builder: (context, state) => const Text('Library category'),
            ),
          ],
        ),
        GoRoute(
          path: '/player',
          builder:
              (context, state) => Scaffold(
                body: SongCategoryLink(
                  song: song,
                  field: SongCategoryField.album,
                ),
              ),
          routes: [
            GoRoute(
              path: 'categories/:field',
              builder:
                  (context, state) => Scaffold(
                    appBar: AppBar(leading: const BackButton()),
                    body: Text(
                      'Player category ${state.uri.queryParameters['value']}',
                    ),
                  ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    router.push<void>('/player');
    await tester.pumpAndSettle();
    await tester.tap(find.text(song.album!));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Player category ${song.album}'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text(song.album!), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
  });

  for (final width in [390.0, 680.0, 800.0]) {
    testWidgets('metadata taps open the matching category at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var playCalls = 0;
      final song = _localSong().copyWith(album: '专辑 / 100% +');
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder:
                (context, state) => Scaffold(
                  body: SongListTile(
                    song: song,
                    index: 0,
                    isNarrow: width == 680,
                    onTap: () => playCalls++,
                  ),
                ),
          ),
          GoRoute(
            path: '/library/categories/:field',
            builder:
                (context, state) => Scaffold(
                  body: Text(
                    '${state.pathParameters['field']}=${state.uri.queryParameters['value']}',
                  ),
                ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [isSongFavoritedProvider.overrideWith((ref, id) => false)],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final (field, value) in [
        ('artist', song.artist!),
        ('album', song.album!),
      ]) {
        expect(tester.getSize(find.text(value)).width, greaterThan(20));
        await tester.tap(find.text(value));
        await tester.pumpAndSettle();
        expect(find.text('$field=$value'), findsOneWidget);
        expect(playCalls, 0);
        router.pop();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(song.title));
      await tester.pumpAndSettle();
      expect(playCalls, 1);
    });
  }

  testWidgets('本地歌曲桌面布局：编辑按钮可见且无溢出', (tester) async {
    await _pump(tester, 1000, onPlayNext: () {}); // 桌面宽度，触发 _buildDesktopLayout

    // 不应有 RenderFlex 溢出异常
    expect(tester.takeException(), isNull);

    // 编辑按钮（tooltip=编辑）应存在
    expect(find.byTooltip('编辑'), findsOneWidget);
    expect(find.byTooltip('下一首播放'), findsOneWidget);

    // 管理标签按钮应存在，且不能把删除按钮挤出操作列
    expect(find.byTooltip('管理标签'), findsOneWidget);
    expect(find.byTooltip('删除'), findsOneWidget);
  });
  for (final entry in [
    (const Locale('zh'), '下一首播放'),
    (const Locale('en'), 'Play next'),
  ]) {
    testWidgets('桌面 ${entry.$1.languageCode} 下一首按钮只触发排队', (tester) async {
      int nextCalls = 0;
      int playCalls = 0;
      await _pump(
        tester,
        1000,
        locale: entry.$1,
        onPlayNext: () => nextCalls++,
        onPlay: () => playCalls++,
      );
      await tester.tap(find.byTooltip(entry.$2));
      await tester.pump();
      expect(nextCalls, 1);
      expect(playCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('窄屏 ${entry.$1.languageCode} 菜单提供下一首播放', (tester) async {
      int nextCalls = 0;
      int playCalls = 0;
      await _pump(
        tester,
        390,
        locale: entry.$1,
        onPlayNext: () => nextCalls++,
        onPlay: () => playCalls++,
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text(entry.$2), findsOneWidget);
      await tester.tap(find.text(entry.$2));
      await tester.pumpAndSettle();
      expect(nextCalls, 1);
      expect(playCalls, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('多选模式不显示下一首播放操作', (tester) async {
    await _pump(tester, 1000, onPlayNext: () {}, selectionMode: true);
    expect(find.byTooltip('下一首播放'), findsNothing);
    await _pump(tester, 390, onPlayNext: () {}, selectionMode: true);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
