import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/lyric_parser.dart';
import '../providers/player_provider.dart';

/// 逐字歌词单行渲染。
///
/// 仅用于**当前行**。以 [Ticker] 在两次 [PlayerState.currentTime] 采样之间做插值，
/// 得到平滑的估计播放位置，据此按每个字已唱的比例裁剪高亮，
/// 实现逐字渐进高亮。暂停时估计位置冻结，恢复/seek 时重新锚定，避免跳变。
class KaraokeLine extends ConsumerStatefulWidget {
  final LyricLine line;

  /// 已唱字的颜色。
  final Color activeColor;

  /// 未唱字的颜色。
  final Color inactiveColor;

  final double fontSize;
  final FontWeight fontWeight;

  /// 文字阴影/描边（视频字幕场景用于保证任意画面上可读）。
  final List<Shadow>? shadows;

  /// 最大行数与行高。
  final int maxLines;
  final double height;

  const KaraokeLine({
    super.key,
    required this.line,
    required this.activeColor,
    required this.inactiveColor,
    required this.fontSize,
    this.fontWeight = FontWeight.bold,
    this.shadows,
    this.maxLines = 2,
    this.height = 1.2,
  });

  @override
  ConsumerState<KaraokeLine> createState() => _KaraokeLineState();
}

class _KaraokeLineState extends ConsumerState<KaraokeLine>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  /// Ticker 单调时钟的最新读数。
  Duration _lastElapsed = Duration.zero;

  /// 锚点：`_anchorPos` 是最近一次权威播放位置，对应 ticker 时钟 `_anchorElapsedMicros`。
  Duration _anchorPos = Duration.zero;
  int _anchorElapsedMicros = 0;
  bool _playing = false;
  double _speed = 1;

  /// 当前估计播放位置（驱动渲染）。
  Duration _estimated = Duration.zero;

  @override
  void initState() {
    super.initState();
    final ps = ref.read(playerStateProvider);
    _anchorPos = ps.currentTime;
    _estimated = ps.currentTime;
    _playing = ps.isPlaying && !ps.isBuffering;
    _speed = ps.speed;
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    _lastElapsed = elapsed;
    final est =
        _playing
            ? _anchorPos +
                Duration(
                  microseconds:
                      ((elapsed.inMicroseconds - _anchorElapsedMicros) * _speed)
                          .round(),
                )
            : _anchorPos;
    // 变化超过约一帧才重绘，避免无谓 setState。
    if ((est.inMicroseconds - _estimated.inMicroseconds).abs() >= 16000) {
      setState(() => _estimated = est);
    }
  }

  /// 用权威位置 [pos] 重新锚定（seek / 周期采样 / 播放态切换）。
  /// 主动请求重绘：暂停态下 seek 不会有 ticker 变化触发重绘。
  void _reanchor(Duration pos) {
    _anchorPos = pos;
    _anchorElapsedMicros = _lastElapsed.inMicroseconds;
    _estimated = pos;
    if (mounted) setState(() {});
  }

  double _wordProgress(LyricWord w) {
    final est = _estimated.inMicroseconds;
    final s = w.start.inMicroseconds;
    final e = w.end.inMicroseconds;
    if (e <= s) return est >= s ? 1.0 : 0.0;
    if (est >= e) return 1.0;
    if (est <= s) return 0.0;
    return (est - s) / (e - s);
  }

  @override
  Widget build(BuildContext context) {
    // 权威播放位置更新 → 重新锚定。
    ref.listen(playerStateProvider.select((s) => s.currentTime), (_, next) {
      _reanchor(next);
    });
    ref.listen(
      playerStateProvider.select(
        (s) => (playing: s.isPlaying && !s.isBuffering, speed: s.speed),
      ),
      (_, next) {
        _reanchor(_estimated);
        _playing = next.playing;
        _speed = next.speed;
      },
    );

    final words = widget.line.words!;
    final text = words.map((word) => word.text).join();
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: widget.fontSize,
        fontWeight: widget.fontWeight,
        height: widget.height,
      ),
    );
    final bounds = <({TextSelection text, double fill})>[];
    var offset = 0;
    for (final word in words) {
      final end = offset + word.text.length;
      final fill = _wordProgress(word);
      if (fill > 0 && end > offset) {
        bounds.add((
          text: TextSelection(baseOffset: offset, extentOffset: end),
          fill: fill,
        ));
      }
      offset = end;
    }

    Text render(Color color, {List<Shadow>? shadows}) => Text(
      text,
      textAlign: TextAlign.center,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
      style: style.copyWith(color: color, shadows: shadows),
    );

    return Stack(
      children: [
        render(widget.inactiveColor, shadows: widget.shadows),
        if (bounds.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: ClipPath(
                  clipper: _KaraokeFill(
                    text: text,
                    style: style,
                    direction: Directionality.of(context),
                    locale: Localizations.maybeLocaleOf(context),
                    scaler: MediaQuery.textScalerOf(context),
                    heightBehavior:
                        DefaultTextStyle.of(context).textHeightBehavior,
                    maxLines: widget.maxLines,
                    bounds: bounds,
                  ),
                  child: render(widget.activeColor),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _KaraokeFill extends CustomClipper<Path> {
  final String text;
  final TextStyle style;
  final TextDirection direction;
  final Locale? locale;
  final TextScaler scaler;
  final TextHeightBehavior? heightBehavior;
  final int maxLines;
  final List<({TextSelection text, double fill})> bounds;

  const _KaraokeFill({
    required this.text,
    required this.style,
    required this.direction,
    required this.locale,
    required this.scaler,
    required this.heightBehavior,
    required this.maxLines,
    required this.bounds,
  });

  @override
  Path getClip(Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textAlign: TextAlign.center,
      locale: locale,
      textScaler: scaler,
      textHeightBehavior: heightBehavior,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(minWidth: size.width, maxWidth: size.width);
    final path = Path();
    for (final bound in bounds) {
      final boxes = painter.getBoxesForSelection(bound.text);
      var remaining =
          boxes.fold(0.0, (width, box) => width + box.right - box.left) *
          bound.fill;
      for (final box in boxes) {
        if (remaining <= 0) break;
        final width = remaining.clamp(0.0, box.right - box.left);
        final left =
            box.direction == TextDirection.rtl ? box.right - width : box.left;
        path.addRect(Rect.fromLTRB(left, box.top, left + width, box.bottom));
        remaining -= width;
      }
    }
    painter.dispose();
    return path;
  }

  @override
  bool shouldReclip(_KaraokeFill oldClipper) => true;
}
