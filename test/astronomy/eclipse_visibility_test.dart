import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/astronomy/eclipse_visibility.dart';

/// Durations are compared with the NASA eclipse catalogue.
void main() {
  EclipseEvent lunarAfter(DateTime from) =>
      EclipseCalculator.nextLunarEclipse(from)!;

  void expectMinutes(Duration? semi, int minutes) =>
      expect(semi!.inSeconds * 2 / 60, closeTo(minutes, 6));

  test('total eclipse of 14 March 2025 has the published durations', () {
    final e = lunarAfter(DateTime.utc(2025, 3, 1));
    expect(e.type, EclipseType.total);
    expectMinutes(e.penumbralSemiDuration, 363);
    expectMinutes(e.partialSemiDuration, 218);
    expectMinutes(e.totalSemiDuration, 65);
  });

  test('penumbral eclipse of 20 February 2027 has no umbral phase', () {
    final e = lunarAfter(DateTime.utc(2027, 2, 1));
    expect(e.type, EclipseType.penumbral);
    expectMinutes(e.penumbralSemiDuration, 241);
    expect(e.partialSemiDuration, isNull);
    expect(e.totalSemiDuration, isNull);
  });

  test('solar eclipses carry no lunar durations', () {
    final e = EclipseCalculator.nextSolarEclipse(DateTime.utc(2027, 1, 1))!;
    expect(e.penumbralSemiDuration, isNull);
  });

  test('the March 2025 eclipse is high in the south from Los Angeles', () {
    final v = LunarEclipseVisibility.compute(
        lunarAfter(DateTime.utc(2025, 3, 1)), 34.05, -118.24);
    expect(v.visibility, MoonVisibility.whole);
    expect(v.altitudeDeg, inInclusiveRange(48, 64));
    expect(v.azimuthDeg, inInclusiveRange(135, 185));
  });

  test('the March 2025 eclipse happens with the Moon down in Karachi', () {
    final v = LunarEclipseVisibility.compute(
        lunarAfter(DateTime.utc(2025, 3, 1)), 24.86, 67.0);
    expect(v.visibility, MoonVisibility.none);
    expect(v.visibleFrom, isNull);
    expect(v.altitudeDeg, isNull);
  });

  test('the February 2027 eclipse is in the west before dawn in Karachi', () {
    final v = LunarEclipseVisibility.compute(
        lunarAfter(DateTime.utc(2027, 2, 1)), 24.86, 67.0);
    expect(v.visibility, isNot(MoonVisibility.none));
    expect(v.altitudeDeg, inInclusiveRange(25, 50));
    expect(compassPoint(v.azimuthDeg!), 'west');
  });

  test('compass points', () {
    expect(compassPoint(0), 'north');
    expect(compassPoint(359), 'north');
    expect(compassPoint(95), 'east');
    expect(compassPoint(225), 'south-west');
  });
}
