import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'radiance_tuning.dart';

/// Whether the glow tuner can be opened. Developer tool: only in debug builds
/// (the debug APKs from CI), never in release builds.
const bool kRadianceTuner = kDebugMode;

/// Opens the glow tuner over the Moon viewer: sliders for the rim, corona, haze
/// and dark-limb accent that change the Moon live, so the look can be tuned on a
/// phone. The barrier is transparent so the Moon stays visible above the panel.
Future<void> showRadianceTuner(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.transparent,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.46,
    ),
    builder: (_) => const RadianceTunerSheet(),
  );
}

class RadianceTunerSheet extends StatefulWidget {
  const RadianceTunerSheet({super.key});

  @override
  State<RadianceTunerSheet> createState() => _RadianceTunerSheetState();
}

class _RadianceTunerSheetState extends State<RadianceTunerSheet> {
  bool _copied = false;

  void _set(RadianceTuning v) {
    radianceTuning.value = v;
    if (_copied) setState(() => _copied = false);
  }

  List<double> _with(List<double> tint, int channel, double v) {
    final out = List<double>.of(tint);
    out[channel] = v;
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF2101522),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<RadianceTuning>(
          valueListenable: radianceTuning,
          builder: (context, t, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Glow tuner',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('tune-reset'),
                    onPressed: () {
                      _set(RadianceTuning.defaults);
                    },
                    child: const Text('Reset'),
                  ),
                  FilledButton.tonal(
                    key: const Key('tune-copy'),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: t.toDartConstants()),
                      );
                      if (mounted) setState(() => _copied = true);
                    },
                    child: Text(_copied ? 'Copied' : 'Copy values'),
                  ),
                ],
              ),
              const _Heading('All layers'),
              _Row('Overall strength', t.intensity, 0.0, 2.0,
                  (v) => _set(t.copyWith(intensity: v))),
              _Row('Reach (Moon radii)', t.reach, 0.5, 3.0,
                  (v) => _set(t.copyWith(reach: v))),
              const _Heading('Rim: the thin bright edge'),
              _Row('Rim brightness', t.rimAmp, 0.0, 0.6,
                  (v) => _set(t.copyWith(rimAmp: v))),
              _Row('Rim width', t.rimScale, 0.01, 0.20,
                  (v) => _set(t.copyWith(rimScale: v))),
              _Colour('Rim colour', t.tintRim,
                  (c, v) => _set(t.copyWith(tintRim: _with(t.tintRim, c, v)))),
              const _Heading('Corona: the band round the rim'),
              _Row('Corona brightness', t.coronaAmp, 0.0, 0.5,
                  (v) => _set(t.copyWith(coronaAmp: v))),
              _Row('Corona starts to fade', t.coronaEdgeStart, 0.0, 1.5,
                  (v) => _set(t.copyWith(coronaEdgeStart: v))),
              _Row('Corona ends', t.coronaEdgeEnd, 0.1, 2.5,
                  (v) => _set(t.copyWith(coronaEdgeEnd: v))),
              _Row('Corona flatness', t.coronaDecay, 0.1, 4.0,
                  (v) => _set(t.copyWith(coronaDecay: v))),
              _Colour(
                  'Corona colour',
                  t.tintCorona,
                  (c, v) => _set(
                      t.copyWith(tintCorona: _with(t.tintCorona, c, v)))),
              const _Heading('Haze: the wide outer layer'),
              _Row('Haze brightness', t.hazeAmp, 0.0, 0.4,
                  (v) => _set(t.copyWith(hazeAmp: v))),
              _Row('Haze falloff', t.hazeScale, 0.1, 3.0,
                  (v) => _set(t.copyWith(hazeScale: v))),
              _Row('Haze final fade starts', t.hazeFadeStart, 0.1, 2.5,
                  (v) => _set(t.copyWith(hazeFadeStart: v))),
              _Colour('Haze colour', t.tintHaze,
                  (c, v) => _set(t.copyWith(tintHaze: _with(t.tintHaze, c, v)))),
              const _Heading('Dark-limb accent'),
              _Row('Accent brightness', t.darkAccentAmp, 0.0, 0.6,
                  (v) => _set(t.copyWith(darkAccentAmp: v))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 2),
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF9FB4E8),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _Row extends StatelessWidget {
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;

  const _Row(this.label, this.value, this.min, this.max, this.onChanged);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          Expanded(
            child: Slider(
              key: Key('tune-$label'),
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              value.toStringAsFixed(2),
              textAlign: TextAlign.end,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      );
}

class _Colour extends StatelessWidget {
  final String label;
  final List<double> tint;
  final void Function(int channel, double value) onChanged;

  const _Colour(this.label, this.tint, this.onChanged);

  @override
  Widget build(BuildContext context) {
    int byte(double v) => (v.clamp(0.0, 1.0) * 255).round();
    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: Color.fromARGB(255, byte(tint[0]), byte(tint[1]), byte(tint[2])),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.white24),
          ),
        ),
        for (var c = 0; c < 3; c++)
          Expanded(
            child: Slider(
              key: Key('tune-$label-${'RGB'[c]}'),
              value: tint[c].clamp(0.0, 1.0).toDouble(),
              activeColor: [Colors.red, Colors.green, Colors.blue][c].shade300,
              onChanged: (v) => onChanged(c, v),
            ),
          ),
      ],
    );
  }
}
