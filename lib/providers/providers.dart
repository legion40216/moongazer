import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/clock/simulation_clock.dart';
import '../core/astronomy/moon_calculator.dart';
import '../core/astronomy/sun_calculator.dart';
import '../core/astronomy/periapsis_calculator.dart';
import '../core/astronomy/eclipse_calculator.dart';
import '../core/astronomy/rise_set_calculator.dart';
import '../core/data/cities.dart';
import '../core/models/geo_location.dart';
import '../core/models/hemisphere.dart';
import '../core/models/moon_state.dart';
import '../core/models/next_lunar_event.dart';
import '../services/location_service.dart';

// ---------------------------------------------------------------------------
// Simulation clock
// ---------------------------------------------------------------------------

final simulationClockProvider =
    StateNotifierProvider<SimulationClockNotifier, ClockState>(
  (ref) => SimulationClockNotifier(),
);

/// Real device time, independent of the simulated astronomy clock.
/// Continues ticking even while a custom date is pinned.
final realTimeProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  while (true) {
    await Future<void>.delayed(const Duration(seconds: 1));
    yield DateTime.now();
  }
});

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class AppSettings {
  final HemisphereMode hemisphereMode;
  final bool soundEnabled;

  const AppSettings({
    this.hemisphereMode = HemisphereMode.auto,
    this.soundEnabled = true,
  });

  AppSettings copyWith({HemisphereMode? hemisphereMode, bool? soundEnabled}) =>
      AppSettings(
        hemisphereMode: hemisphereMode ?? this.hemisphereMode,
        soundEnabled: soundEnabled ?? this.soundEnabled,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    HemisphereMode mode = HemisphereMode.auto;
    final saved = prefs.getString('hemisphere_mode');
    if (saved != null) {
      mode = HemisphereMode.values
          .firstWhere((m) => m.name == saved, orElse: () => HemisphereMode.auto);
    } else if (prefs.containsKey('northern_hemisphere')) {
      // Migrate the pre-location setting: the old key only exists if the
      // user explicitly toggled the hemisphere, so honour that choice.
      mode = (prefs.getBool('northern_hemisphere') ?? true)
          ? HemisphereMode.north
          : HemisphereMode.south;
    }

    state = AppSettings(
      hemisphereMode: mode,
      soundEnabled: prefs.getBool('sound_enabled') ?? true,
    );
  }

  Future<void> setHemisphereMode(HemisphereMode mode) async {
    state = state.copyWith(hemisphereMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('hemisphere_mode', mode.name);
  }

  Future<void> toggleSound() async {
    state = state.copyWith(soundEnabled: !state.soundEnabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sound_enabled', state.soundEnabled);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(),
);

// ---------------------------------------------------------------------------
// Location
// ---------------------------------------------------------------------------

class LocationState {
  final GeoLocation? location;
  final bool isLoading;
  final String? error;

  const LocationState({this.location, this.isLoading = false, this.error});
}

final locationServiceProvider =
    Provider<LocationService>((ref) => GeolocatorLocationService());

class LocationNotifier extends StateNotifier<LocationState> {
  final LocationService _service;
  static const _prefsKey = 'location';

  LocationNotifier(this._service) : super(const LocationState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = GeoLocation.decode(prefs.getString(_prefsKey));
    if (saved != null && mounted) {
      state = LocationState(location: saved);
    }
  }

  Future<void> _save(GeoLocation? loc) async {
    final prefs = await SharedPreferences.getInstance();
    if (loc == null) {
      await prefs.remove(_prefsKey);
    } else {
      await prefs.setString(_prefsKey, loc.encode());
    }
  }

  /// Ask the device for an approximate position.
  Future<void> useGps() async {
    state = LocationState(location: state.location, isLoading: true);
    try {
      final fix = await _service.currentFix();
      final loc = GeoLocation(
        latitude: fix.latitude,
        longitude: fix.longitude,
        name: 'Current location',
        timeZoneName: null, // device zone
        source: LocationSource.gps,
      );
      await _save(loc);
      if (mounted) state = LocationState(location: loc);
    } on LocationFailure catch (e) {
      if (mounted) {
        state = LocationState(location: state.location, error: e.message);
      }
    } catch (_) {
      if (mounted) {
        state = LocationState(
            location: state.location,
            error: const LocationFailure(LocationFailureReason.unknown).message);
      }
    }
  }

  Future<void> useCity(City city) async {
    final loc = city.toLocation();
    await _save(loc);
    if (mounted) state = LocationState(location: loc);
  }

  Future<void> clear() async {
    await _save(null);
    if (mounted) state = const LocationState();
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, LocationState>(
  (ref) => LocationNotifier(ref.read(locationServiceProvider)),
);

// ---------------------------------------------------------------------------
// Moon state – computed each clock tick
// ---------------------------------------------------------------------------

class MoonStateNotifier extends StateNotifier<MoonState> {
  final Ref _ref;

  // Eclipse data is expensive to compute; cache it and refresh periodically
  EclipseEvent? _cachedSolarEclipse;
  EclipseEvent? _cachedLunarEclipse;
  DateTime? _lastEclipseCalc;
  bool _eclipseRefreshQueued = false;

  // Moonrise/moonset cache (a few ms to compute, so don't redo it every tick)
  MoonRiseSet? _riseSet;
  GeoLocation? _riseSetLocation;
  DateTime? _riseSetCalcTime;

  /// The clock's jump count the last time we looked. When the clock reports a
  /// different one, the user jumped (picked a date, or left Skip/Pinned): every
  /// time-dependent cache is thrown away rather than trusting "time moved far
  /// enough" thresholds, so results for the old date are never shown.
  int _seenJumpCount;

  MoonStateNotifier(Ref ref)
      : _ref = ref,
        _seenJumpCount = ref.read(simulationClockProvider).jumpCount,
        super(_initialState(ref)) {
    _ref.listen(simulationClockProvider, (_, clock) {
      _update(clock);
    });
    _ref.listen(settingsProvider, (_, __) {
      _update(_ref.read(simulationClockProvider));
    });
    _ref.listen(locationProvider, (_, __) {
      _update(_ref.read(simulationClockProvider));
    });
    // Compute initial eclipses after first frame
    _scheduleEclipseRefresh();
  }

  static MoonState _initialState(Ref ref) {
    final clock = ref.read(simulationClockProvider);
    return _buildState(
      clock.displayTime,
      isNorthern: true,
      clockMode: clock.mode,
      solar: null,
      lunar: null,
      location: null,
      riseSet: null,
    );
  }

  void _update(ClockState clock) {
    final settings = _ref.read(settingsProvider);
    final location = _ref.read(locationProvider).location;
    final dt = clock.displayTime;

    if (clock.jumpCount != _seenJumpCount) {
      _seenJumpCount = clock.jumpCount;
      _discardTimeCaches();
    }

    // Refresh the eclipse cache if it is empty, time has moved a lot, or a
    // cached eclipse has already passed (possible in Skip Time mode)
    final solarPassed =
        _cachedSolarEclipse != null && _cachedSolarEclipse!.date.isBefore(dt);
    final lunarPassed =
        _cachedLunarEclipse != null && _cachedLunarEclipse!.date.isBefore(dt);
    // The time offset is the only thing that moves time backwards without a
    // jump; a cached eclipse found for a later moment would then be stale.
    final movedBack =
        _lastEclipseCalc != null && dt.isBefore(_lastEclipseCalc!);
    if (_lastEclipseCalc == null ||
        dt.difference(_lastEclipseCalc!).abs().inHours > 24 ||
        movedBack ||
        solarPassed ||
        lunarPassed) {
      _scheduleEclipseRefresh();
    }

    state = _buildState(
      dt,
      isNorthern: resolveNorthern(settings.hemisphereMode, location),
      clockMode: clock.mode,
      solar: _cachedSolarEclipse,
      lunar: _cachedLunarEclipse,
      location: location,
      riseSet: _riseSetFor(dt, location),
    );
  }

  /// Forget everything computed for the previous moment in time. Eclipses go
  /// back to null (the UI shows "Calculating…") until the new search finishes;
  /// moonrise/moonset are recomputed immediately by [_riseSetFor].
  void _discardTimeCaches() {
    _cachedSolarEclipse = null;
    _cachedLunarEclipse = null;
    _lastEclipseCalc = null;
    _riseSet = null;
    _riseSetLocation = null;
    _riseSetCalcTime = null;
  }

  MoonRiseSet? _riseSetFor(DateTime dt, GeoLocation? location) {
    if (location == null) {
      _riseSet = null;
      _riseSetLocation = null;
      _riseSetCalcTime = null;
      return null;
    }
    final cached = _riseSet;
    final calcTime = _riseSetCalcTime;
    // Any step back recomputes: even a few minutes (the time offset) can put
    // a rise or set that had passed ahead again.
    final stale = cached == null ||
        calcTime == null ||
        _riseSetLocation != location ||
        dt.isBefore(calcTime) ||
        dt.difference(calcTime) > const Duration(minutes: 10) ||
        (cached.nextRise != null && !dt.isBefore(cached.nextRise!)) ||
        (cached.nextSet != null && !dt.isBefore(cached.nextSet!));
    if (stale) {
      _riseSet = RiseSetCalculator.withRecent(
        dt.toUtc(),
        location.latitude,
        location.longitude,
        lookBack: kRecentRiseSetWindow,
      );
      _riseSetLocation = location;
      _riseSetCalcTime = dt;
    }
    return _riseSet;
  }

  /// Run the eclipse search on the next microtask (once, however many callers
  /// ask), so the UI can paint "Calculating…" first.
  void _scheduleEclipseRefresh() {
    if (_eclipseRefreshQueued) return;
    _eclipseRefreshQueued = true;
    Future.microtask(() {
      _eclipseRefreshQueued = false;
      _refreshEclipses();
    });
  }

  void _refreshEclipses() {
    if (!mounted) return;
    // Read the clock now, not when this was scheduled: if the user jumped
    // again in between, we compute for where they are, never for where they were.
    final dt = _ref.read(simulationClockProvider).displayTime;
    _cachedSolarEclipse = EclipseCalculator.nextSolarEclipse(dt);
    _cachedLunarEclipse = EclipseCalculator.nextLunarEclipse(dt);
    _lastEclipseCalc = dt;

    // Trigger a state rebuild with fresh eclipse data
    _update(_ref.read(simulationClockProvider));
  }

  static MoonState _buildState(
    DateTime dt, {
    required bool isNorthern,
    required ClockMode clockMode,
    required EclipseEvent? solar,
    required EclipseEvent? lunar,
    required GeoLocation? location,
    required MoonRiseSet? riseSet,
  }) {
    final pos = MoonCalculator.calculate(dt);
    final sunDist = SunCalculator.distanceKm(dt);

    final lunation = MoonCalculator.lunation(dt);

    return MoonState(
      displayTime: dt,
      utcTime: dt.toUtc(),
      illumination: pos.illumination,
      ageInDays: pos.ageInDays,
      phase: pos.phase,
      elongation: pos.elongation,
      moonDistanceKm: pos.distanceKm,
      sunDistanceKm: sunDist,
      lastNewMoon: lunation.lastNewMoon,
      firstQuarter: lunation.firstQuarter,
      fullMoon: lunation.fullMoon,
      lastQuarter: lunation.lastQuarter,
      nextNewMoon: lunation.nextNewMoon,
      nextPerigee: PeriapsisCalculator.nextPerigee(dt),
      nextApogee: PeriapsisCalculator.nextApogee(dt),
      nextSolarEclipse: solar,
      nextLunarEclipse: lunar,
      location: location,
      nextMoonrise: riseSet?.nextRise,
      nextMoonset: riseSet?.nextSet,
      lastMoonrise: riseSet?.lastRise,
      lastMoonset: riseSet?.lastSet,
      isNorthernHemisphere: isNorthern,
      clockMode: clockMode,
    );
  }
}

final moonStateProvider =
    StateNotifierProvider<MoonStateNotifier, MoonState>(
  (ref) => MoonStateNotifier(ref),
);
