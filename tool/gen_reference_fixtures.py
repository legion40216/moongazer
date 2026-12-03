#!/usr/bin/env python3
"""Regenerate test/fixtures/reference_dates.json from an independent ephemeris.

Expected values come from Don Cross's Astronomy Engine, NOT from this app's own
calculators and not from memory. Run from the project root:

    pip install astronomy-engine
    python3 tool/gen_reference_fixtures.py

The sampling is seeded, so the same library version produces the same file.
Covers 1900-2100, the range the date picker allows.
"""
import json
import random
from importlib.metadata import version

import astronomy as A

AU_KM = 149597870.7
OUT = "test/fixtures/reference_dates.json"
rng = random.Random(1900_2100)


def iso(t):
    return t.Utc().strftime("%Y-%m-%dT%H:%M:%SZ")


def rand_time(y0=1900, y1=2100):
    return A.Time.Make(rng.randint(y0, y1), rng.randint(1, 12), rng.randint(1, 28),
                       rng.randint(0, 23), rng.randint(0, 59), 0)


def make(y, mo, d, h=0, mi=0):
    return A.Time.Make(y, mo, d, h, mi, 0)


# ── 1. Instantaneous values ──────────────────────────────────────────────────
# Hand-picked edge cases first (1900 and 2100 are NOT leap years; 1904, 2000
# and 2096 are), then random instants.
edge = [
    make(1900, 1, 1), make(1900, 2, 28, 23, 30), make(1900, 3, 1, 0, 30),
    make(1904, 2, 29, 12), make(2000, 2, 29, 12), make(2096, 2, 29, 12),
    make(2100, 2, 28, 23, 30), make(2100, 3, 1, 0, 30), make(2100, 12, 31, 23),
]
moon_samples = []
for t in edge + [rand_time() for _ in range(90)]:
    moon_samples.append({
        "utc": iso(t),
        "illumination": A.Illumination(A.Body.Moon, t).phase_fraction,
        "moonKm": A.GeoMoon(t).Length() * AU_KM,
        "sunKm": A.GeoVector(A.Body.Sun, t, True).Length() * AU_KM,
    })

# ── 2. Lunations: the five events around an instant ──────────────────────────
events = []
q = A.SearchMoonQuarter(make(1899, 11, 1))
while q.time.Utc().year <= 2101:
    events.append((q.quarter, q.time))
    q = A.NextMoonQuarter(q)
new_idx = [i for i, (k, _) in enumerate(events) if k == 0]

lunations = []
tries = 0
while len(lunations) < 80:
    tries += 1
    t = rand_time(1900, 2100)
    j = max(i for i, n in enumerate(new_idx) if events[n][1].ut <= t.ut) \
        if events[new_idx[0]][1].ut <= t.ut else None
    if j is None or j + 1 >= len(new_idx):
        continue
    n0, n1 = new_idx[j], new_idx[j + 1]
    # Skip instants within 2 days of a new moon: which lunation "contains" them
    # is then a matter of definition, not accuracy.
    if min(abs(t.ut - events[n0][1].ut), abs(events[n1][1].ut - t.ut)) < 2.0:
        continue
    assert events[n0 + 1][0] == 1 and events[n0 + 2][0] == 2 and events[n0 + 3][0] == 3
    lunations.append({
        "utc": iso(t),
        "lastNew": iso(events[n0][1]),
        "firstQuarter": iso(events[n0 + 1][1]),
        "full": iso(events[n0 + 2][1]),
        "lastQuarter": iso(events[n0 + 3][1]),
        "nextNew": iso(events[n1][1]),
    })

# ── 3. Perigee / apogee (20 of each) ─────────────────────────────────────────
apsides, counts = [], {"perigee": 0, "apogee": 0}
while min(counts.values()) < 20:
    ap = A.SearchLunarApsis(rand_time())
    kind = "perigee" if ap.kind == A.ApsisKind.Pericenter else "apogee"
    if counts[kind] < 20:
        counts[kind] += 1
        apsides.append({"kind": kind, "utc": iso(ap.time)})

# ── 4. Eclipses (12 in 1900-1999 and 12 in 2000-2100, for each body) ─────────
# `strict` is the type we insist on, or null when the case is too close to a
# classification boundary for "type" to be an accuracy question (the app's
# own docs note a rare one-step difference on knife-edge lunar cases).


def solar_strict(e):
    kind = str(e.kind).split(".")[-1].lower()
    # Only centrally-hitting eclipses: the type is unambiguous there. A hybrid
    # is reported by the engine as annular or total; the test allows both.
    if kind in ("total", "annular") and e.distance < 5500:
        return kind
    return None


def lunar_strict(e):
    kind = str(e.kind).split(".")[-1].lower()
    if kind == "total" and e.sd_total >= 6:
        return "total"
    if kind == "partial" and e.sd_partial >= 6 and 0.05 < e.obscuration < 0.9:
        return "partial"
    return None


solar, lunar, seen = [], [], set()
for y0, y1 in ((1900, 1999), (2000, 2100)):
    n = 0
    while n < 12:
        e = A.SearchGlobalSolarEclipse(rand_time(y0, y1))
        key = ("s", iso(e.peak))
        if key in seen:
            continue
        seen.add(key)
        n += 1
        solar.append({"utc": iso(e.peak), "strict": solar_strict(e),
                      "engineKind": str(e.kind).split(".")[-1].lower()})
    n = 0
    while n < 12:
        e = A.SearchLunarEclipse(rand_time(y0, y1))
        key = ("l", iso(e.peak))
        if key in seen:
            continue
        seen.add(key)
        n += 1
        lunar.append({"utc": iso(e.peak), "strict": lunar_strict(e),
                      "engineKind": str(e.kind).split(".")[-1].lower()})

# ── 5. Moonrise / moonset: next of each after an instant, 8 places ───────────
places = [
    ("Karachi", 24.8607, 67.0011), ("London", 51.5074, -0.1278),
    ("Sydney", -33.8688, 151.2093), ("New York", 40.7128, -74.006),
    ("Quito", -0.1807, -78.4678), ("Singapore", 1.3521, 103.8198),
    ("Ushuaia", -54.8019, -68.303), ("Oslo", 59.9139, 10.7522),
]
rise_set = []


def add_rise_set(name, lat, lon, t):
    obs = A.Observer(lat, lon, 0)
    rise = A.SearchRiseSet(A.Body.Moon, obs, A.Direction.Rise, t, 3)
    sett = A.SearchRiseSet(A.Body.Moon, obs, A.Direction.Set, t, 3)
    rise_set.append({"place": name, "lat": lat, "lon": lon, "from": iso(t),
                     "rise": iso(rise) if rise else None,
                     "set": iso(sett) if sett else None})


for name, lat, lon in places:
    for _ in range(5):
        add_rise_set(name, lat, lon, rand_time())
for name, lat, lon in places[:3]:           # the ends of the allowed range
    add_rise_set(name, lat, lon, make(1900, 1, 2))
    add_rise_set(name, lat, lon, make(2100, 12, 27))

out = {
    "generatedWith": "astronomy-engine " + version("astronomy-engine"),
    "range": "1900-2100",
    "moonSamples": moon_samples,
    "lunations": lunations,
    "apsides": apsides,
    "solarEclipses": solar,
    "lunarEclipses": lunar,
    "riseSet": rise_set,
}
with open(OUT, "w") as f:
    json.dump(out, f, indent=1)
    f.write("\n")
print({k: len(v) for k, v in out.items() if isinstance(v, list)})
