import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:songloft_flutter/features/player/domain/lyric_parser.dart';
import 'package:songloft_flutter/features/player/domain/player_state.dart';
import 'package:songloft_flutter/features/player/presentation/providers/player_provider.dart';
import 'package:songloft_flutter/features/player/presentation/widgets/karaoke_line.dart';

/// 受控的假 PlayerNotifier：跳过真实 build 副作用，仅暴露可写的播放位置/播放态，
/// 便于确定性地驱动逐字高亮。
class _FakePlayerNotifier extends PlayerNotifier {
  @override
  PlayerState build() => const PlayerState(isPlaying: false);

  void setPosition(Duration d) => state = state.copyWith(currentTime: d);
}

Finder _fill() => find.descendant(
  of: find.byType(KaraokeLine),
  matching: find.byType(ClipPath),
);

double _filledWidth(WidgetTester tester) {
  final fill = _fill();
  final clip = tester.widget<ClipPath>(fill);
  return clip.clipper!.getClip(tester.getSize(fill)).getBounds().width;
}

void main() {
  const active = Color(0xFFFF0000); // 红=已唱
  const inactive = Color(0xFF808080); // 灰=未唱

  Future<_FakePlayerNotifier> pumpKaraoke(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [playerStateProvider.overrideWith(_FakePlayerNotifier.new)],
    );
    addTearDown(container.dispose);

    // [00:00.000]<0,1000>A<1000,1000>B → A:[0,1s) B:[1s,2s)
    final line =
        LyricParser.parseWordByWord('[00:00.000]<0,1000>A<1000,1000>B').single;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: KaraokeLine(
              line: line,
              activeColor: active,
              inactiveColor: inactive,
              fontSize: 18,
            ),
          ),
        ),
      ),
    );
    return container.read(playerStateProvider.notifier) as _FakePlayerNotifier;
  }

  testWidgets('before the first word only the inactive line is painted', (
    tester,
  ) async {
    await pumpKaraoke(tester);
    expect(_fill(), findsNothing);
    expect(tester.widget<Text>(find.text('AB')).style?.color, inactive);
  });

  testWidgets('word progress fills half a character from its leading edge', (
    tester,
  ) async {
    final player = await pumpKaraoke(tester);
    player.setPosition(const Duration(seconds: 1));
    await tester.pump();
    final firstWord = _filledWidth(tester);

    player.setPosition(const Duration(milliseconds: 1500));
    await tester.pump();
    final partial = _filledWidth(tester);

    player.setPosition(const Duration(seconds: 3));
    await tester.pump();
    final full = _filledWidth(tester);

    expect(firstWord, greaterThan(0));
    expect(partial, closeTo((firstWord + full) / 2, 0.1));
    expect(find.text('AB'), findsNWidgets(2));
  });
}
