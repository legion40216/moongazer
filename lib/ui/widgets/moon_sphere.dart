import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/astronomy/moon_lighting.dart';
import '../../core/astronomy/moon_orientation.dart';
import 'lunar_radiance.dart';
import 'radiance_tuning.dart';
import 'moon_canvas_widget.dart';

/// Master switch for the shader moon on the home screen. Set to false to go
/// back to the photo-plus-shadow [MoonCanvasWidget] everywhere.
const bool kUseShaderMoon = true;

/// The GPU resources, loaded once and shared by every [MoonSphere].
class _MoonGpuAssets {
  final ui.FragmentProgram program;
  final ui.Image color;
  final ui.Image normal;
  const _MoonGpuAssets(this.program, this.color, this.normal);

  static Future<_MoonGpuAssets?>? _cached;
  static Future<_MoonGpuAssets?> load() => _cached ??= _load();

  static Future<_MoonGpuAssets?> _load() async {
    try {
      final program =
          await ui.FragmentProgram.fromAsset('shaders/moon_sphere.frag');
      final color = await _image('assets/moon/moon_color.jpg');
      final normal = await _image('assets/moon/moon_normal.png');
      return _MoonGpuAssets(program, color, normal);
    } catch (e) {
      // No shader support or a missing asset: callers fall back to the 2D moon.
      debugPrint('MoonSphere: falling back to the 2D moon ($e)');
      return null;
    }
  }

  static Future<ui.Image> _image(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}

/// The Moon drawn as a lit, textured sphere (colour map + crater relief),
/// lit from the real Sun direction for the given elongation.
///
/// Same inputs as [MoonCanvasWidget] so it can replace it one-for-one. While
/// the textures load, or if the shader can't run on this device, it shows the
/// [MoonCanvasWidget] instead, so the Moon is never blank.
///
/// [orientation] turns the surface (the Sun stays put); the default is the
/// real sky view.
class MoonSphere extends StatefulWidget {
  final double illumination; // 0.0 – 1.0 (used by the fallback)
  final double elongation; // 0° – 360°, 0 = new, 180 = full
  final bool isNorthernHemisphere;
  final double size;
  final MoonOrientation orientation;
  final String? semanticLabel;

  const MoonSphere({
    super.key,
    required this.illumination,
    required this.elongation,
    required this.isNorthernHemisphere,
    this.size = 220,
    this.orientation = MoonOrientation.sky,
    this.semanticLabel,
  });

  @override
  State<MoonSphere> createState() => _MoonSphereState();
}

class _MoonSphereState extends State<MoonSphere> {
  _MoonGpuAssets? _assets;
  ui.FragmentShader? _shader;
  ui.FragmentShader? _radianceShader;

  @override
  void initState() {
    super.initState();
    // The radiance loads on its own: if it fails the Moon still renders, just
    // without it.
    LunarRadianceProgram.load().then((program) {
      if (!mounted || program == null) return;
      setState(() => _radianceShader = program.fragmentShader());
    });
    _MoonGpuAssets.load().then((assets) {
      if (!mounted || assets == null) return;
      setState(() {
        _assets = assets;
        _shader = assets.program.fragmentShader();
      });
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    _radianceShader?.dispose();
    super.dispose();
  }

  Widget _fallback() => MoonCanvasWidget(
        illumination: widget.illumination,
        elongation: widget.elongation,
        isNorthernHemisphere: widget.isNorthernHemisphere,
        size: widget.size,
      );

  /// The radiance, drawn over the disc in a square larger than the Moon. It
  /// overflows this widget's box (which keeps reporting [MoonSphere.size]).
  /// Its own repaint boundary means it is drawn again only when the phase
  /// changes, not on every frame of a drag.
  Widget _radiance(ui.FragmentShader shader, double discDiameter) {
    // Listens to the live glow values, so the tuner in the Moon viewer can
    // change this Moon (and the one on the home screen) while the app runs.
    return ValueListenableBuilder<RadianceTuning>(
      valueListenable: radianceTuning,
      builder: (context, tuning, _) {
        final side = tuning.canvasSide(discDiameter);
        return IgnorePointer(
          child: OverflowBox(
            minWidth: side,
            maxWidth: side,
            minHeight: side,
            maxHeight: side,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.square(side),
                painter: LunarRadiancePainter(
                  shader: shader,
                  sun: MoonLighting.sunDirection(
                    elongationDeg: widget.elongation,
                    isNorthern: widget.isNorthernHemisphere,
                  ),
                  discRadius: discDiameter / 2,
                  tuning: tuning,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _gpuMoon(_MoonGpuAssets assets, ui.FragmentShader shader) {
    final d = widget.size - 4; // same disc radius as MoonCanvasWidget
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: d,
            height: d,
            child: CustomPaint(
              painter: _MoonShaderPainter(
                shader: shader,
                color: assets.color,
                normal: assets.normal,
                sun: MoonLighting.sunDirection(
                  elongationDeg: widget.elongation,
                  isNorthern: widget.isNorthernHemisphere,
                ),
                bodyToView: widget.orientation
                    .bodyToView(isNorthern: widget.isNorthernHemisphere),
              ),
            ),
          ),
          // On top of the disc: outside the Moon it only adds light to the
          // sky, and its rim also bleeds a little inwards onto the Moon's edge.
          if (_radianceShader != null) _radiance(_radianceShader!, d),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assets = _assets;
    final shader = _shader;
    final Widget inner = (assets != null && shader != null)
        ? KeyedSubtree(
            key: const ValueKey('gpu'),
            child: _gpuMoon(assets, shader),
          )
        : KeyedSubtree(
            key: const ValueKey('fallback'),
            child: _fallback(),
          );

    final moon = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [...previous, if (current != null) current],
        ),
        child: inner,
      ),
    );

    final label = widget.semanticLabel;
    if (label == null) return ExcludeSemantics(child: moon);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: moon),
    );
  }
}

class _MoonShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final ui.Image color;
  final ui.Image normal;
  final Vec3 sun;
  final Mat3 bodyToView;

  // Look-and-feel knobs: tune these on a real device.
  static const double earthshine = 0.04;
  // 1.0 = the normal map as shipped, which is built at 12x the real slopes
  // (too harsh: black crater outlines). 0.25 is about 3x real, which keeps
  // a rugged terminator without exaggerating the whole surface.
  static const double relief = 0.25;
  static const double softness = 0.14;

  const _MoonShaderPainter({
    required this.shader,
    required this.color,
    required this.normal,
    required this.sun,
    required this.bodyToView,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c0 = bodyToView.col(0);
    final c1 = bodyToView.col(1);
    final c2 = bodyToView.col(2);
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, sun.x)
      ..setFloat(3, sun.y)
      ..setFloat(4, sun.z)
      ..setFloat(5, c0.x)
      ..setFloat(6, c0.y)
      ..setFloat(7, c0.z)
      ..setFloat(8, c1.x)
      ..setFloat(9, c1.y)
      ..setFloat(10, c1.z)
      ..setFloat(11, c2.x)
      ..setFloat(12, c2.y)
      ..setFloat(13, c2.z)
      ..setFloat(14, earthshine)
      ..setFloat(15, relief)
      ..setFloat(16, softness)
      ..setImageSampler(0, color)
      ..setImageSampler(1, normal);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  // Cheap to redraw, and the inputs change rarely; always repaint.
  @override
  bool shouldRepaint(_MoonShaderPainter old) => true;
}
