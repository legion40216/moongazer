# 🌕 MoonGazer

A modern Flutter reimplementation of the classic 1998 Windows astronomy app **MnGazer.exe** by Webster Publishing.

Built mobile-first for iOS and Android, with cross-platform desktop support.

---

## ✨ Features

- **Animated star field** — 1,000 twinkling stars as live background
- **Real moon phase renderer** — real lunar photo with a hemisphere-aware phase terminator and glow
- **Live astronomy data** — all calculated from Jean Meeus algorithms (no fake data)
  - Moon phase, illumination %, age in days
  - Moon distance & Sun distance (km)
  - Last/next new moon, first/last quarter, full moon
  - Next perigee & apogee
  - Next solar & lunar eclipse with type (Total / Partial / Annular / Hybrid / Non-central / Penumbral) and a countdown
- **Moonrise & moonset** for your location (GPS or a bundled list of ~70 cities), shown in that city's own time zone
- **Skip Time mode** — accelerated simulation (1 hour/sec) to watch the moon cycle
- **Hemisphere toggle** — Northern / Southern (mirrors moon orientation)
- **Neil Armstrong audio** — "one small step…" plays on launch (NASA public domain)
- **Fully offline** — all calculations run on-device

---

## 🚀 Quick Start

### 1. Prerequisites

```bash
# Install Flutter (https://flutter.dev/docs/get-started/install)
flutter --version  # should be ≥ 3.0.0
```

### 2. Clone your GitHub repo and add these files

```bash
git clone https://github.com/YOUR_USERNAME/moongazer.git
cd moongazer
# Copy all files from this project into the repo
```

### 3. Add the audio asset

Copy your `mngazer.wav` (the Neil Armstrong recording) into:
```
assets/audio/mngazer.wav
```

> The file is NASA content and is in the **public domain** in the US.

### 4. Install dependencies & run

```bash
flutter pub get
flutter run                  # runs on connected device/emulator
flutter run -d chrome        # runs in browser (audio may not play)
```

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

---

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

## 🗺 Roadmap (Phase 2+)

- [x] Moonrise / moonset times (location-aware)
- [ ] Push notifications (Phase 5b)
- [ ] Monthly phase calendar
- [ ] Home screen widget
- [ ] Planet positions overlay
- [ ] Dark sky / red-light mode
- [ ] Date picker (jump to any historical/future date)
- [ ] Apple Watch / Wear OS companion

---

## ⚖️ Legal

The original `MnGazer.exe` carries a **Copyright 1998 Webster Publishing Pty Ltd** notice.  
Before publishing under the MoonGazer name or using original moon artwork, confirm you hold the necessary rights.

The Neil Armstrong audio (`mngazer.wav`) is NASA content and is in the **public domain** in the United States.

---

## 🤝 Contributing

PRs welcome. Run `flutter test` before submitting.
