import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/astronomy/moon_lighting.dart';
import '../../core/astronomy/moon_orientation.dart';
import 'moon_canvas_widget.dart';

/// Master switch for the shader moon on the home screen. Set to false to go
/// back to the photo-plus-shadow [MoonCanvasWidget] everywhere.
const bool kUseShaderMoon = true;

/// Master multiplier for the exterior lunar radiance. Set to zero to disable
/// every glow contribution without changing the Moon surface renderer.
const double kMoonRadianceStrength = 1.0;

/// Independent look-and-feel controls for the four exterior contributions.
/// Radii are fractions of the projected lunar radius; falloff is exponential.
abstract final class MoonRadianceTuning {
  // Inner silver-white rim.
  static const double innerIntensity = 0.13;
  static const double innerRadius = 0.025;
  static const double innerFalloff = 1.35;
  static const Color innerColor = Color(0xFFEAF1FF);

  // Ice-blue / cobalt mid corona: the main visual character.
  static const double midIntensity = 0.115;
  static const double midRadius = 0.145;
  static const double midFalloff = 1.65;
  static const Color midColor = Color(0xFF78A9FF);

  // Wide, faint indigo-blue outer aureole.
  static const double outerIntensity = 0.055;
  static const double outerRadius = 0.285;
  static const double outerFalloff = 1.8;
  static const Color outerColor = Color(0xFF394FAD);

  // Optional near-symmetrical ambient night-sky bloom.
  static const double ambientIntensity = 0.035;
  static const double ambientRadius = 0.30;
  static const double ambientFalloff = 1.9;
  static const Color ambientColor = Color(0xFF526FC4);
}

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

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Widget _fallback() => MoonCanvasWidget(
        illumination: widget.illumination,
        elongation: widget.elongation,
        isNorthernHemisphere: widget.isNorthernHemisphere,
        size: widget.size,
      );

  Widget _gpuMoon(_MoonGpuAssets assets, ui.FragmentShader shader) {
    final discDiameter = widget.size - 4; // same disc diameter as the 2D moon
    final moonRadius = discDiameter / 2;
    // The painter gets extra pixels around the unchanged lunar disc. The
    // outermost configured layer fits inside this expanded region.
    final padding = moonRadius * 0.45;
    final paintDiameter = discDiameter + padding * 2;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          OverflowBox(
            minWidth: paintDiameter,
            maxWidth: paintDiameter,
            minHeight: paintDiameter,
            maxHeight: paintDiameter,
            child: SizedBox(
              width: paintDiameter,
              height: paintDiameter,
              child: CustomPaint(
                painter: _MoonShaderPainter(
                  shader: shader,
                  color: assets.color,
                  normal: assets.normal,
                  moonRadius: moonRadius,
                  sun: MoonLighting.sunDirection(
                    elongationDeg: widget.elongation,
                    isNorthern: widget.isNorthernHemisphere,
                  ),
                  bodyToView: widget.orientation
                      .bodyToView(isNorthern: widget.isNorthernHemisphere),
                ),
              ),
            ),
          ),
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
  final double moonRadius;
  final Vec3 sun;
  final Mat3 bodyToView;

  // Existing lunar surface tuning knobs: intentionally unchanged.
  static const double earthshine = 0.04;
  static const double relief = 1.0;
  static const double softness = 0.14;

  const _MoonShaderPainter({
    required this.shader,
    required this.color,
    required this.normal,
    required this.moonRadius,
    required this.sun,
    required this.bodyToView,
  });

  static void _setColor(
    ui.FragmentShader shader,
    int offset,
    Color color,
  ) {
    shader
      ..setFloat(offset, color.red / 255.0)
      ..setFloat(offset + 1, color.green / 255.0)
      ..setFloat(offset + 2, color.blue / 255.0);
  }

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
      ..setFloat(17, moonRadius)
      ..setFloat(18, MoonRadianceTuning.innerIntensity)
      ..setFloat(19, MoonRadianceTuning.innerRadius)
      ..setFloat(20, MoonRadianceTuning.innerFalloff)
      ..setFloat(21, MoonRadianceTuning.midIntensity)
      ..setFloat(22, MoonRadianceTuning.midRadius)
      ..setFloat(23, MoonRadianceTuning.midFalloff)
      ..setFloat(24, MoonRadianceTuning.outerIntensity)
      ..setFloat(25, MoonRadianceTuning.outerRadius)
      ..setFloat(26, MoonRadianceTuning.outerFalloff)
      ..setFloat(27, MoonRadianceTuning.ambientIntensity)
      ..setFloat(28, MoonRadianceTuning.ambientRadius)
      ..setFloat(29, MoonRadianceTuning.ambientFalloff)
      ..setFloat(30, kMoonRadianceStrength)
      ..setImageSampler(0, color)
      ..setImageSampler(1, normal);

    _setColor(shader, 31, MoonRadianceTuning.innerColor);
    _setColor(shader, 34, MoonRadianceTuning.midColor);
    _setColor(shader, 37, MoonRadianceTuning.outerColor);
    _setColor(shader, 40, MoonRadianceTuning.ambientColor);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  // Cheap to redraw, and the inputs change rarely; always repaint.
  @override
  bool shouldRepaint(_MoonShaderPainter old) => true;
}
