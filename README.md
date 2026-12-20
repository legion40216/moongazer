# 🌕 MoonGazer

A modern Flutter reimplementation of the classic 1998 Windows astronomy app **MnGazer.exe** by Webster Publishing.

Built mobile-first for iOS and Android, with cross-platform desktop support.

---

## ✨ Features

- **3D Moon with Lunar Radiance** — a lit, textured Moon you can rotate (tap the Moon), wrapped in three distinct layers of light (a thin bright rim, a blue corona band, a wide faint haze), brightest on the sunlit limb and gone by about half a radius. Tune it in `lib/ui/widgets/lunar_radiance.dart`; preview any phase without a phone with `tool/lunar_radiance_reference.py`
- **Animated star field** — 1,000 twinkling stars as live background
- **Real moon phase renderer** — real lunar photo with a hemisphere-aware phase terminator and glow
- **Live astronomy data** — all calculated from Jean Meeus algorithms (no fake data)
  - Moon phase, illumination %, age in days
  - Moon distance & Sun distance (km)
  - Last/next new moon, first/last quarter, full moon
  - Next perigee & apogee
  - Next solar & lunar eclipse with type (Total / Partial / Annular / Hybrid / Non-central / Penumbral) and a countdown
- **Moonrise & moonset** for your location (GPS or a bundled list of ~70 cities), shown in that city's own time zone
- **Reminders** — optional notifications for full moon, new moon, and solar/lunar eclipses (on-device, opt-in)
- **Pick Date** — one-tap jumps to famous moments (Sputnik 1, Apollo 11, Hubble, Y2K, the 2024 eclipse, 2100) or any date and time from 1900 to 2100 (your phone's local time). Phase, moonrise/moonset, lunar events and eclipses all follow the chosen moment; A picked moment opens **stopped** and is named in the **VIEWING** card if it is one of the famous ones; **Play** runs it at normal speed. The card (local and UTC time) is tagged **SELECTED** while a date is applied, and a small real-world time strip appears above the moon whenever the screen is not on the current time. **Back to selected date** returns, stopped, to the moment you picked once you have played or skipped on from it, and tapping the real-world time strip returns to live. The chosen date is never saved, so the app always starts live
- **Phase calendar** — a month grid of moon icons (the **Calendar** tab). Days with a new, quarter or full moon are labelled; tapping a day shows the Moon then, and those days open at the exact moment of the phase. Browse 1900–2100
- **Tonight's summary** — a row above the Upcoming card opens a sheet that sums up one night in everyday words: a one-line answer, the phase (with "waxing", "crescent" and the like explained), sunset to sunrise, moonrise and moonset, the Moon's highest point, when the sky is fully dark, and any phase, perigee, apogee or lunar eclipse that night. "Tonight" is the night in progress if there is one (at 3 am it is still last evening's), otherwise the coming night, and it follows the date being viewed. Without a location it shows the phase only. It does not know the weather
- **Time offset** — a TIME SOURCE strip above the VIEWING card shifts live time up to 6 hours either way (slider with PAST / NOW / FUTURE marks and zero in the middle, or ← 1h / 1h → and ← 5m / 5m → buttons; the slider moves in five-minute steps) to see how the Moon will look later tonight or looked earlier. While the offset is non-zero, the real-world time panel above the moon shows the device time and date; on live time it disappears again when the offset returns to zero. The VIEWING card shows the shifted time and is tagged **OFFSET**. **Tap the real-world time panel to return to live** — the single way back to the present; it clears the offset or the selected date and any Skip or pause. Pause freezes the shifted moment; Play resumes from that exact moment at 1× instead of jumping forward to real now. Skip Time starts from the shifted moment and returns to it on Stop. Picking a date clears the offset. It is never saved, so the app always starts on the real time
- **Next lunar event** — a card under the time slider counts down from the viewed time to the next quarter, full or new moon, perigee or apogee, and is headed **APPROACHING** within 24 hours. With a location set it also shows the next moonrise or moonset
- **Skip Time mode** — accelerated simulation at 1 min/s, 1 hour/s (the original speed), 1 day/s or 1 week/s (chosen with the speed buttons that appear while skipping), with Pause/Play; it can also run from a picked date, and **Stop** returns to that date
- **Header** — above the moon: one strip with the date on screen (marked **LIVE** on plain live time) and its local and UTC times, then the **N / S** hemisphere toggle (mirrors moon orientation) and the notification bell. **Settings** is a tab in the bottom navigation. The **VIEWING** card is hidden on plain live time and appears once you offset, pick a date, pause or skip
- **Notifications (in the app only)** — the bell drops a panel from the top with what is due in the next 5 minutes above what has passed (moonrise and moonset for 6 hours, phases, perigee and apogee for a day, eclipses for 3 days). A red dot marks something due that you haven't looked at. It follows the device clock and sends nothing to the phone; it is separate from Reminders
- **Optional launch audio** — the bundled Neil Armstrong "one small step" recording plays on launch when Sound is enabled; playback can be toggled from the bottom controls
- **Fully offline** — all calculations run on-device

---

## 🚀 Quick Start

### 1. Prerequisites

Install a Flutter SDK that includes **Dart 3.12.0 or newer**. The Dart constraint is defined in `pubspec.yaml` (`>=3.12.0 <4.0.0`). Check both tools before continuing:

```bash
flutter --version
dart --version  # should be ≥ 3.12.0
```

### 2. Clone the repository

```bash
git clone https://github.com/legion40216/moongazer.git
cd moongazer
```

### 3. Check the bundled assets

The audio file is case-sensitive and must be located at:

```text
assets/audio/MNGAZER.WAV
```

The asset is already declared in `pubspec.yaml`; keep the filename's uppercase spelling when working on case-sensitive filesystems. The moon photograph is loaded from `assets/images/moon.jpg`.

The launch audio is optional at runtime: playback can be switched off with the Sound control. If you are working from a source archive that does not include the WAV, obtain the correctly licensed asset before adding it; do not rename a different recording and assume it is equivalent.

### 4. Install dependencies & run

```bash
flutter pub get
flutter devices               # list connected devices and emulators
flutter run -d <device-id>    # run on the selected device
```

You can also run `flutter run` when only one target device is available.

---

## 🧪 Run Tests

```bash
flutter test
```

Tests validate against known NASA-confirmed astronomical events:
- Full moon Jan 25 2024 17:54 UTC ✓
- New moon Feb 9 2024 22:59 UTC ✓  
- First quarter Mar 17 2024 04:11 UTC ✓
- Perihelion (Sun closest) in January ✓
- Moon distance bounds 356,000–406,700 km ✓

**Historical accuracy (1900–2100).** `test/astronomy/historical_reference_test.dart`
checks moon/sun values, lunations, perigee/apogee, eclipses and moonrise/moonset
against an independent ephemeris ([Astronomy Engine](https://github.com/cosinekitty/astronomy)).
The expected values are in `test/fixtures/reference_dates.json`, produced by
`tool/gen_reference_fixtures.py` (`pip install astronomy-engine`, then
`python3 tool/gen_reference_fixtures.py`). Times are within a few minutes
across the whole range; the main limit is the app's fixed TT−UT correction.

Other test folders: `test/clock/` (simulation clock), `test/providers/`
(picked date → MoonState, cache invalidation) and `test/ui/` (date-picker and time-offset widget flows).

---

## 🔔 Reminders

Turn on reminders from the **Reminders** card. Everything is local: notifications are scheduled
on the device by the OS, nothing is sent to a server, and nothing is on until you switch it on
(the system permission prompt appears only then).

How they behave:

- **Choose what**: full moon, new moon, solar eclipses, lunar eclipses. **Choose when**: 1 hour,
  3 hours or 1 day before.
- **Quiet hours**: a reminder is never delivered between 22:00 and 07:00. If the lead time lands
  then, it moves to 21:00 the evening before, so it still arrives ahead of the event.
- **One reminder per event**: if an eclipse and a new/full moon coincide, you get the eclipse
  reminder only.
- **Lunar eclipses** skip faint penumbral ones. With a location set, they also skip eclipses that
  happen while the Moon is below your horizon.
- **Solar eclipses** are announced as global events. Whether *you* can see one depends on the
  path of the shadow, which the app does not compute, and the notification says so.
- **Look-ahead**: new/full moons are scheduled ~4 months ahead and eclipses ~1 year ahead, and the
  schedule is topped up whenever the app is opened. If you never open the app, reminders
  eventually run out.
- Reminders use *inexact* alarms on Android (no special permission needed), so they can arrive a
  few minutes late. Some phone makers (Xiaomi, Huawei, …) kill background alarms aggressively; see
  <https://dontkillmyapp.com> if reminders don't show.
- Skip Time never affects reminders: they are always planned from the real clock.

### Platform setup for reminders

- **Android**: this repository's `AndroidManifest.xml` already includes the boot receiver
  permission and notification-plugin receivers. `android/app/build.gradle.kts` already enables
  core-library desugaring and includes `desugar_jdk_libs:2.1.4`; no manual Gradle edit is needed
  unless you regenerate or replace those files. If you do, preserve those settings and use a
  current Flutter/Android Gradle toolchain.
- **iOS**: an iOS Runner project is not included in this repository yet. If you add the iOS target,
  generate its platform scaffold with `flutter create --platforms=ios .`, then follow the current
  `flutter_local_notifications` iOS setup instructions for that generated project. Also add the
  location usage description shown in the Location section below.

## 📍 Location & privacy

Moonrise and moonset need a position. In **Moonrise & Moonset → Set location** you can:

- tap **Use my location (GPS)** — only *approximate* location is requested (moonrise shifts by
  under a minute per ~15 km, so precise tracking is pointless). The position is stored on the
  device only and is never sent anywhere.
- or **pick a city** from the bundled list (works fully offline, no permission needed).

The moon orientation (northern/southern sky) follows your latitude by default; you can force
either hemisphere in the same sheet.

### Platform setup for GPS

- **Android** — `ACCESS_COARSE_LOCATION` is declared in `AndroidManifest.xml`. If you regenerated
  the manifest with `flutter create`, make sure that line is still there.
- **iOS** — add this to `ios/Runner/Info.plist`:
  ```xml
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>MoonGazer uses your approximate location to calculate moonrise and moonset times.</string>
  ```

## 🎯 Accuracy

Every calculation is validated against an independent ephemeris
([Astronomy Engine](https://github.com/cosinekitty/astronomy)). Measured results:

| Quantity | Result |
|---|---|
| Moon distance | within ~44 km (~0.01 %) |
| Sun distance | within ~13,000 km (~0.01 %) |
| Moon illumination | within 0.3 percentage points |
| New / quarter / full moon times | within ~1 minute (2000–2100) |
| Solar eclipses (2000–2100) | 226 / 226 found, all types correct, time within ~3 min |
| Lunar eclipses (2000–2100) | 228 / 228 found, time within ~3 min; 2 knife-edge type calls differ |
| Moonrise / moonset | median 3 s, worst 35 s (919 events, 12 locations, 55°S–69°N) |
| Apogee time | within ~2 minutes |
| Perigee time | within ~30 minutes (rms ~7 min) — display as a date only |

Known limits: ΔT (TT−UT) is a fixed 69 s, which is right for the 2020s and drifts by about a
second per year; the perigee table has two coefficients that were corrected empirically
against the reference rather than from the printed table (see comment in
`periapsis_calculator.dart`).

## 🏗 Architecture

```
lib/
├── core/
│   ├── astronomy/
│   │   ├── astro_math.dart          — trig utils, formatters
│   │   ├── julian_date.dart         — JD ↔ DateTime (Meeus Ch. 7)
│   │   ├── moon_calculator.dart     — phase, illumination, events (Ch. 47–49)
│   │   ├── sun_calculator.dart      — Sun distance (Ch. 25)
│   │   ├── periapsis_calculator.dart — perigee/apogee (Ch. 50)
│   │   ├── lunar_ephemeris.dart     — Moon position (Ch. 47) for rise/set
│   │   ├── rise_set_calculator.dart — moonrise / moonset
│   │   └── eclipse_calculator.dart  — eclipse prediction (Ch. 54)
│   ├── models/
│   │   └── moon_state.dart          — all computed data for one tick
│   └── clock/
│       └── simulation_clock.dart    — real time vs skip-time mode
├── providers/
│   └── providers.dart               — Riverpod: clock, settings, moon state
├── services/
│   └── audio_service.dart           — Neil Armstrong quote on launch
└── ui/
    ├── theme/app_theme.dart         — deep space dark + lime green
    ├── screens/main_screen.dart     — main scrollable screen
    └── widgets/
        ├── star_field_widget.dart   — 1000-star animated canvas
        ├── moon_canvas_widget.dart  — lunar photo + phase shadow renderer
        └── info_cards.dart          — all data cards + bottom controls
```

---

## 📐 Algorithms

All astronomy calculations use **Jean Meeus, "Astronomical Algorithms" 2nd ed.**:

| Feature | Chapter |
|---|---|
| Julian Date conversions | 7 |
| Moon illumination & phase angle | 47–48 |
| Moon phase event dates | 49 |
| Moon distance (km) | 47 Table B |
| Perigee / apogee | 50 |
| Eclipse prediction | 54 |
| Sun distance | 25 |

---

## 🗺 Roadmap

- [x] Moonrise / moonset times (location-aware)
- [x] Reminders for full moon, new moon and eclipses
- [ ] Monthly phase calendar
- [ ] Home screen widget
- [ ] Planet positions overlay
- [ ] Dark sky / red-light mode
- [x] Date picker (jump to any date 1900–2100)
- [ ] Apple Watch / Wear OS companion

---

## ⚖️ Legal

The original `MnGazer.exe` carries a **Copyright 1998 Webster Publishing Pty Ltd** notice.  
Before publishing under the MoonGazer name or using original moon artwork, confirm you hold the necessary rights.

The Neil Armstrong audio (`mngazer.wav`) is NASA content and is in the **public domain** in the United States.

---

## 🤝 Contributing

PRs welcome. Run `flutter test` before submitting.
