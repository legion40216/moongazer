#!/usr/bin/env python3
"""Regenerate test/fixtures/sun_events.json from Astronomy Engine.

    pip install astronomy-engine
    python3 tool/gen_sun_fixtures.py
"""
import json

import astronomy as A

OUT = "test/fixtures/sun_events.json"
PLACES = [("Karachi", 24.8607, 67.0011), ("London", 51.5074, -0.1278),
          ("Reykjavik", 64.1466, -21.9426), ("Sydney", -33.8688, 151.2093),
          ("Quito", -0.1807, -78.4678)]
STARTS = [(1900, 1, 15), (1969, 7, 20), (2000, 3, 20), (2026, 12, 12),
          (2027, 6, 21), (2100, 9, 1)]


def iso(t):
    return t.Utc().strftime("%Y-%m-%dT%H:%M:%SZ")


rows = []
for name, lat, lon in PLACES:
    obs = A.Observer(lat, lon, 0)
    for y, mo, d in STARTS:
        start = A.Time.Make(y, mo, d, 0, 0, 0)
        for rising, direction in ((True, A.Direction.Rise), (False, A.Direction.Set)):
            for alt, t in (
                (-0.833, A.SearchRiseSet(A.Body.Sun, obs, direction, start, 1)),
                (-18.0, A.SearchAltitude(A.Body.Sun, obs, direction, start, 1, -18)),
            ):
                if t is not None:
                    rows.append({"place": name, "lat": lat, "lon": lon,
                                 "from": iso(start), "altitude": alt,
                                 "rising": rising, "utc": iso(t)})
with open(OUT, "w") as f:
    json.dump(rows, f, indent=1)
    f.write("\n")
print(len(rows), "events")
