import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chart/chart.dart';

/// 谱面回放预览。
///
/// 坐标与音符位置逻辑移植自 sim-phi（GPL-3.0）的渲染器：
/// - 判定线 / 音符使用 `floorPosition`（速度事件累积）计算位置；
/// - 屏幕映射 `matX(x) = width * x`、`matY(y) = height * (1 - y)`；
/// - 音符偏移 `dx = ±scaleX * positionX`、`dy = scaleY * (floorNote - floorLine) * speed`。
class ChartPlayerPage extends StatefulWidget {
  const ChartPlayerPage({
    super.key,
    required this.chart,
    this.audioPath,
    this.coverPath,
  });

  final PhigrosChart chart;
  final String? audioPath;
  final String? coverPath;

  @override
  State<ChartPlayerPage> createState() => _ChartPlayerPageState();
}

class _NoteInstance {
  const _NoteInstance(this.note, this.line);

  final ChartNote note;
  final JudgeLine line;

  double get seconds => note.time * 1.875 / line.bpm;
  double get holdSeconds => note.holdTime * 1.875 / line.bpm;
}

class _NoteImages {
  const _NoteImages({this.hitFx});

  final ui.Image? hitFx;
}

/// 渲染用判定线：事件插值 + 速度累积（floorPosition）。
class _RenderLine {
  _RenderLine(this.line, this.notes) {
    _buildSpeedTable();
  }

  final JudgeLine line;
  final List<_NoteInstance> notes;
  final List<_SpeedSegment> _speedSegments = [];

  void _buildSpeedTable() {
    final events = line.speedEvents;
    if (events.isEmpty) {
      _speedSegments.add(
        const _SpeedSegment(startSeconds: 0, endSeconds: 1e9, floor: 0, value: 1),
      );
      return;
    }
    // 初始地板 = 第一个事件的开始时间（秒）。
    var floor = events.first.startTime * 1.875 / line.bpm;
    for (final event in events) {
      final startSeconds = event.startTime * 1.875 / line.bpm;
      final endSeconds = event.endTime * 1.875 / line.bpm;
      final value = event.start <= 0 ? 1.0 : event.start;
      _speedSegments.add(
        _SpeedSegment(
          startSeconds: startSeconds,
          endSeconds: endSeconds <= startSeconds ? startSeconds + 1e-6 : endSeconds,
          floor: floor,
          value: value,
        ),
      );
      floor += (endSeconds - startSeconds) * value;
    }
  }

  /// 当前时刻的判定线状态：屏幕比例 x/y（0..1）、旋转（度）、透明度。
  (double x, double y, double angle, double alpha) stateAt(double seconds) {
    final tT = seconds * line.bpm / 1.875;
    return (
      _value(line.moveEvents, tT, vertical: false, defaultValue: 0.5),
      _value(line.moveEvents, tT, vertical: true, defaultValue: 0.5),
      _value(line.rotateEvents, tT),
      _value(line.alphaEvents, tT, defaultValue: 1),
    );
  }

  /// 指定时刻的"地板位置"（速度事件累积）。
  double floorAt(double seconds) {
    _SpeedSegment? chosen;
    for (final segment in _speedSegments) {
      if (segment.startSeconds <= seconds) {
        chosen = segment;
      } else {
        break;
      }
    }
    if (chosen == null) return 0;
    if (seconds >= chosen.endSeconds) {
      return chosen.floor + (chosen.endSeconds - chosen.startSeconds) * chosen.value;
    }
    return chosen.floor + (seconds - chosen.startSeconds) * chosen.value;
  }

  static double _value(
    List<ChartEvent> events,
    double tT, {
    bool vertical = false,
    double defaultValue = 0,
  }) {
    ChartEvent? chosen;
    for (final event in events) {
      if (event.startTime <= tT) {
        chosen = event;
      } else {
        break;
      }
    }
    if (chosen == null) return defaultValue;
    return chosen.valueAt(tT, vertical: vertical);
  }
}

class _SpeedSegment {
  const _SpeedSegment({
    required this.startSeconds,
    required this.endSeconds,
    required this.floor,
    required this.value,
  });

  final double startSeconds;
  final double endSeconds;
  final double floor;
  final double value;
}

class _ChartPlayerPageState extends State<ChartPlayerPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  AudioPlayer? _player;
  double _time = 0;
  double _speed = 1;
  bool _playing = true;
  bool _immersive = false;

  _NoteImages _images = const _NoteImages();

  late final List<_RenderLine> _lines;
  late final double _duration;

  @override
  void initState() {
    super.initState();
    final lines = <_RenderLine>[];
    for (final line in widget.chart.judgeLines) {
      final notes = line.notes
          .map((note) => _NoteInstance(note, line))
          .toList(growable: false)
        ..sort((a, b) => a.seconds.compareTo(b.seconds));
      lines.add(_RenderLine(line, notes));
    }
    lines.sort((a, b) => a.line.zOrder.compareTo(b.line.zOrder));
    _lines = List.unmodifiable(lines);
    _duration = math.max(widget.chart.durationSeconds, 0.1);
    _ticker = createTicker(_onTick)..start();
    _loadImages();

    final audioPath = widget.audioPath;
    if (audioPath != null) {
      final player = AudioPlayer();
      _player = player;
      player.setSource(DeviceFileSource(audioPath)).catchError((Object _) {});
    }
  }

  Future<void> _loadImages() async {
    final hitFx = await _loadImage('assets/phira/hit_fx.png');
    if (!mounted) return;
    setState(() => _images = _NoteImages(hitFx: hitFx));
  }

  static Future<ui.Image?> _loadImage(String path) async {
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } on Object {
      return null;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (!_playing || dt <= 0 || dt > 0.5) return;
    setState(() {
      _time += dt * _speed;
      if (_time >= _duration) {
        _time = 0;
        _seekAudio(Duration.zero);
        _player?.resume();
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _player?.dispose();
    if (defaultTargetPlatform == TargetPlatform.android) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _togglePlay() {
    final next = !_playing;
    setState(() => _playing = next);
    final player = _player;
    if (player == null) return;
    if (next) {
      player.resume();
    } else {
      player.pause();
    }
  }

  void _seekAudio(Duration position) {
    _player?.seek(position);
  }

  void _toggleImmersive() {
    final next = !_immersive;
    setState(() => _immersive = next);
    if (defaultTargetPlatform == TargetPlatform.android) {
      SystemChrome.setEnabledSystemUIMode(
        next ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: _immersive
          ? null
          : AppBar(
              title: Text(widget.chart.title ?? '谱面预览'),
              actions: [
                if (widget.chart.difficulty != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Center(
                      child: Text(
                        widget.chart.difficulty!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: '沉浸模式',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: _toggleImmersive,
                ),
              ],
            ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: _immersive ? _toggleImmersive : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.coverPath != null)
                    Image.file(
                      File(widget.coverPath!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  if (widget.coverPath != null)
                    Container(color: Colors.black.withValues(alpha: 0.55)),
                  CustomPaint(
                    painter: _ChartPlayerPainter(
                      lines: _lines,
                      time: _time,
                      images: _images,
                      drawBackground: widget.coverPath == null,
                    ),
                    size: Size.infinite,
                  ),
                  if (_immersive)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 16,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              '点击屏幕退出沉浸模式',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!_immersive) _buildControls(theme),
        ],
      ),
    );
  }

  Widget _buildControls(ThemeData theme) {
    String format(double seconds) {
      final whole = seconds.floor();
      final minutes = whole ~/ 60;
      final rest = (whole % 60).toString().padLeft(2, '0');
      return '$minutes:$rest';
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: _togglePlay,
                  icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                ),
                const SizedBox(width: 8),
                Text(
                  '${format(_time)} / ${format(_duration)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (widget.audioPath != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.music_note,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
                const Spacer(),
                SegmentedButton<double>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0.5, label: Text('0.5×')),
                    ButtonSegment(value: 1, label: Text('1×')),
                    ButtonSegment(value: 2, label: Text('2×')),
                  ],
                  selected: {_speed},
                  onSelectionChanged: (selection) {
                    setState(() => _speed = selection.first);
                  },
                ),
              ],
            ),
            Slider(
              value: _time.clamp(0.0, _duration),
              max: _duration,
              onChanged: (value) {
                setState(() => _time = value);
                _seekAudio(Duration(milliseconds: (value * 1000).round()));
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 渲染器：位置公式移植自 sim-phi 的 `updateByTime` / `setAlpha`。
class _ChartPlayerPainter extends CustomPainter {
  _ChartPlayerPainter({
    required this.lines,
    required this.time,
    required this.images,
    this.drawBackground = true,
  });

  final List<_RenderLine> lines;
  final double time;
  final _NoteImages images;
  final bool drawBackground;

  static const _typeColors = <NoteType, Color>{
    NoteType.tap: Color(0xFF22E0FF),
    NoteType.drag: Color(0xFFFFC145),
    NoteType.hold: Color(0xFFFF4D8D),
    NoteType.flick: Color(0xFFB388FF),
  };

  /// 音符贴图在 8080 基准下的宽度（约 10% 屏宽）。
  static const _noteBaseWidth = 0.10;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final screenW = size.width;
    final screenH = size.height;
    double matX(double x) => screenW * x;
    double matY(double y) => screenH * (1 - y);
    final scaleX = screenW * 0.05625;
    final scaleY = screenH * 0.6;
    final noteWidth = screenW * _noteBaseWidth;

    if (drawBackground) {
      final background = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0D14), Color(0xFF141A2A)],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, background);
    }

    for (final renderLine in lines) {
      final (moveX, moveY, angleDeg, alpha) = renderLine.stateAt(time);
      if (alpha <= 0.01) continue;

      final lineX = matX(moveX);
      final lineY = matY(moveY);
      final angle = -angleDeg * math.pi / 180;
      final cosr = math.cos(angle);
      final sinr = math.sin(angle);

      // 判定线
      canvas.save();
      canvas.translate(lineX, lineY);
      canvas.rotate(angle);
      canvas.drawLine(
        Offset(-screenW, 0),
        Offset(screenW, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.06 * alpha)
          ..strokeWidth = 18,
      );
      canvas.drawLine(
        Offset(-screenW, 0),
        Offset(screenW, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.4 * alpha)
          ..strokeWidth = 2,
      );
      canvas.restore();

      final lineFloor = renderLine.floorAt(time);
      final windowStart = time - 0.16;
      var lo = 0;
      var hi = renderLine.notes.length;
      while (lo < hi) {
        final mid = (lo + hi) >> 1;
        if (renderLine.notes[mid].seconds < windowStart) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }

      for (var i = lo; i < renderLine.notes.length; i++) {
        final instance = renderLine.notes[i];
        final dt = instance.seconds - time;
        if (dt > 4) break;
        final noteFloor = renderLine.floorAt(instance.seconds);
        final dy = (noteFloor - lineFloor) * scaleY * instance.note.speed;
        if (dy.abs() > screenH * 2.5) continue;

        final isAbove = instance.note.above;
        final nCos = isAbove ? cosr : -cosr;
        final nSin = isAbove ? sinr : -sinr;
        final dx = (isAbove ? 1 : -1) * scaleX * instance.note.positionX;
        final x = lineX + dx * nCos + dy * nSin;
        final y = lineY + dx * nSin - dy * nCos;

        // 过线后 0.16s 淡出（sim-phi 行为）。
        final elapsed = time - instance.seconds;
        final noteAlpha = elapsed > 0
            ? math.max(1 - elapsed / 0.16, 0)
            : 1.0;
        if (noteAlpha <= 0) continue;

        _drawNote(
          canvas,
          instance,
          x,
          y,
          math.atan2(nSin, nCos),
          noteWidth,
          noteAlpha * alpha,
          screenH,
          elapsed,
        );
      }
    }
  }

  void _drawNote(
    Canvas canvas,
    _NoteInstance instance,
    double x,
    double y,
    double rotation,
    double noteWidth,
    double alpha,
    double screenH,
    double elapsed,
  ) {
    final type = instance.note.type;
    final color = _typeColors[type] ?? Colors.white;
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: alpha);

    final hitFx = images.hitFx;
    if (hitFx != null && elapsed > 0 && elapsed < 0.15) {
      final size = noteWidth * 2.2;
      canvas.drawImageRect(
        hitFx,
        const Rect.fromLTWH(0, 0, 125, 125),
        Rect.fromCenter(center: Offset(x, y), width: size, height: size),
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.8 * (1 - elapsed / 0.15),
          ),
      );
    }

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rotation);

    if (type == NoteType.hold) {
      final length = instance.holdSeconds * screenH * 0.6;
      canvas.drawLine(
        Offset(0, 0),
        Offset(0, length),
        Paint()
          ..color = color.withValues(alpha: alpha * 0.65)
          ..strokeWidth = noteWidth * 0.55
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(0, length),
        noteWidth * 0.32,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    switch (type) {
      case NoteType.flick:
        final path = Path()
          ..moveTo(0, -noteWidth * 0.55)
          ..lineTo(-noteWidth * 0.5, noteWidth * 0.35)
          ..lineTo(noteWidth * 0.5, noteWidth * 0.35)
          ..close();
        canvas.drawPath(path, paint);
      case NoteType.drag:
        final path = Path()
          ..moveTo(0, -noteWidth * 0.45)
          ..lineTo(noteWidth * 0.45, 0)
          ..lineTo(0, noteWidth * 0.45)
          ..lineTo(-noteWidth * 0.45, 0)
          ..close();
        canvas.drawPath(path, paint);
      case NoteType.tap:
      case NoteType.hold:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: noteWidth,
              height: noteWidth * 0.32,
            ),
            Radius.circular(noteWidth * 0.16),
          ),
          paint,
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChartPlayerPainter oldDelegate) =>
      oldDelegate.time != time ||
      oldDelegate.lines != lines ||
      oldDelegate.drawBackground != drawBackground ||
      oldDelegate.images != images;
}
