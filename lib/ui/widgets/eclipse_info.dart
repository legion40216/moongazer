import '../../core/astronomy/eclipse_calculator.dart';

/// The fixed explanatory text for one kind of eclipse.
class EclipseInfo {
  final String summary;
  final String howItWorks;
  final List<String> facts;

  const EclipseInfo(this.summary, this.howItWorks, this.facts);
}

EclipseInfo eclipseInfo(EclipseEvent event) =>
    event.isSolar ? _solar(event.type) : _lunar(event.type);

EclipseInfo _solar(EclipseType type) => switch (type) {
      EclipseType.total => const EclipseInfo(
          'The Moon covers the whole Sun along a narrow path on Earth.',
          'The Moon is close enough to look at least as large as the Sun, so '
              'the tip of its dark shadow reaches Earth. Outside that path the '
              'eclipse is partial.',
          [
            'Totality at any one place lasts at most about 7½ minutes.',
            'The Sun\'s faint outer atmosphere, the corona, shows during '
                'totality.',
          ],
        ),
      EclipseType.annular => const EclipseInfo(
          'The Moon crosses the middle of the Sun but leaves a bright ring '
              'around it.',
          'The Moon is farther from Earth than usual, so it looks slightly '
              'smaller than the Sun. Its dark shadow ends before reaching '
              'Earth.',
          [
            'The ring can last up to about 12 minutes.',
            'Eye protection is needed for the whole eclipse, including the '
                'ring.',
          ],
        ),
      EclipseType.hybrid => const EclipseInfo(
          'An eclipse that is total in some places and annular in others.',
          'The tip of the Moon\'s shadow only just reaches Earth. Because '
              'Earth is curved, some places are inside it and others just '
              'beyond it.',
          [
            'Only about 1 in 20 solar eclipses is hybrid.',
            'Where it is total, totality is short.',
          ],
        ),
      EclipseType.nonCentral => const EclipseInfo(
          'The edge of the Moon\'s central shadow touches Earth, but its '
              'centre line misses.',
          'The Moon passes slightly above or below the Sun, so only part of '
              'its central shadow grazes Earth near a pole.',
          [
            'These eclipses are rare.',
            'Most places that see it see only a partial eclipse.',
          ],
        ),
      _ => const EclipseInfo(
          'The Moon covers only part of the Sun.',
          'The Moon passes above or below the line to the Sun. Its central '
              'shadow misses Earth and only the faint outer shadow reaches it.',
          [
            'About a third of solar eclipses are partial.',
            'The Sun is never fully covered anywhere.',
          ],
        ),
    };

EclipseInfo _lunar(EclipseType type) => switch (type) {
      EclipseType.total => const EclipseInfo(
          'The whole Moon passes into Earth\'s dark inner shadow.',
          'Earth sits between the Sun and the full Moon. Sunlight bent through '
              'Earth\'s atmosphere still reaches the Moon, usually turning it '
              'coppery red.',
          [
            'Totality can last up to about 1 hour 47 minutes.',
            'Everyone with the Moon above the horizon sees the same phase at '
                'the same moment.',
          ],
        ),
      EclipseType.partial => const EclipseInfo(
          'Part of the Moon passes into Earth\'s dark inner shadow.',
          'Earth sits between the Sun and the full Moon, but slightly off '
              'line, so only part of the Moon enters the dark shadow.',
          [
            'The curved edge of the shadow shows that Earth is round.',
            'The rest of the Moon stays in the faint outer shadow.',
          ],
        ),
      _ => const EclipseInfo(
          'The Moon passes through Earth\'s faint outer shadow and dims only '
              'slightly.',
          'From the Moon, Earth would cover just part of the Sun, so some '
              'sunlight still reaches all of the surface. The Moon never '
              'enters the dark inner shadow.',
          [
            'The shading is subtle and easy to miss.',
            'About a third of lunar eclipses are penumbral.',
          ],
        ),
    };
