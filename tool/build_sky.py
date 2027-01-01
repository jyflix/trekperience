"""Builds lib/data/catalog/stars_data.dart, and the reference positions that
test/domain/sky_test.dart checks the astronomy against.

    python -I tool/build_sky.py stars <data folder>   # writes the Dart file
    python -I tool/build_sky.py reference              # prints rows for the test

The data folder is `package/data` of the npm package d3-celestial 0.7.35
(c) 2015 Olaf Frohn, BSD-3-Clause. It is read as JSON; nothing in it is run.
Needs numpy and Pillow for `stars`, and astropy 8 for `reference`.

What `stars` keeps:
- every star down to magnitude 5, brightest first, six bytes each: right
  ascension (16 bits), declination (16 bits, signed), magnitude and B-V;
- where the stars of our figures stand in that list, by Hipparcos number;
- the Milky Way, no longer as five nested outlines but as one byte of
  brightness for every cell of a grid along the galaxy. A phone can colour a
  mesh in one go, and it has no edges, like the real thing.
"""

import base64
import json
import sys

FAINTEST = 5.0

# The stars that lib/domain/sky/sights.dart draws or names.
WANTED = [
    54061, 53910, 58001, 59774, 62956, 65378, 67301, 65477,  # Saptarishi, Arundhati
    11767,  # Dhruva
    27989, 24436, 25336, 27366, 26727, 26311, 25930, 26207,  # Mriga
    17702, 17847, 17499, 17573, 17608, 17531,  # Krittika
    3179, 746, 4427, 6686, 8886,  # Sharmishtha
    102098, 100453, 102488, 97165, 95947, 98110,  # Hamsa
    80763, 78820, 78401, 78265, 80112, 81266, 82396, 82514, 82729, 84143, 86228, 87073,
    86670, 85927, 85696,  # Vrishchika
    59803, 61359, 60965, 59316, 59199,  # Hasta
    60718, 62434, 61084, 59747,  # Trishanku
    36850, 37826,  # Punarvasu
    97649, 97278, 98036,  # Shravana
    49669, 49583, 50583, 50335, 48455, 47908,  # Magha
    32349, 30438, 69673, 65474, 91262, 21421,  # Lubdhaka, Agastya, Swati, Chitra, Abhijit, Rohini
    24608, 37279, 113368, 7588, 71683, 68702,  # bright, without a confirmed Indian name
]

# The Milky Way grid: every 2.5 degrees along it, 27 steps across, 30 degrees each side.
ALONG, ACROSS, REACH = 144, 27, 30.0


def stars(folder):
    import numpy as np
    from PIL import Image, ImageChops, ImageDraw, ImageFilter

    def read(name):
        with open(f"{folder}/{name}", encoding="utf-8") as f:
            return json.load(f)

    rows = []
    for f in read("stars.6.json")["features"]:
        mag = float(f["properties"]["mag"])
        if mag > FAINTEST and f["id"] not in WANTED:
            continue
        ra, dec = f["geometry"]["coordinates"]
        rows.append((mag, int(f["id"]), ra % 360, dec, float(f["properties"]["bv"] or 0.4)))
    rows.sort()
    packed = bytearray()
    for mag, _, ra, dec, bv in rows:
        packed += (round(ra / 360 * 65536) % 65536).to_bytes(2, "little")
        packed += round(dec / 90 * 32767).to_bytes(2, "little", signed=True)
        packed.append(max(0, min(255, round((mag + 2) * 32))))
        packed.append(max(0, min(255, round((bv + 0.5) * 80))))
    index = {hip: i for i, (_, hip, *_) in enumerate(rows)}
    names = read("starnames.json")
    for hip in WANTED:
        r = rows[index[hip]]
        n = names[str(hip)]
        print(f"{hip:7} {n['desig']:>4} {n['c']} {n['name']:18} mag {r[0]:5} ra {r[2]:8.3f} dec {r[3]:8.3f}",
              file=sys.stderr)

    # Milky Way: paint the five outlines on a map of the sky, sum, soften, and
    # look the sum up along the galaxy. The map is three skies wide, so that an
    # outline that crosses its edge, or goes all the way round, stays whole.
    wide, tall = 1440, 720
    soft = np.zeros((tall, wide))
    # The outermost outline is the vaguest, so it is softened the most.
    for f, blur in zip(read("mw.json")["features"], [22, 12, 6, 5, 5]):
        level = Image.new("1", (wide * 3, tall))
        for polygon in f["geometry"]["coordinates"]:
            for ring in polygon:
                xs = np.degrees(np.unwrap(np.radians([x for x, _ in ring])))
                points = list(zip(xs, [y for _, y in ring]))
                if abs(xs[-1] - xs[0]) > 180:  # round the whole sky: fill to the south pole
                    points += [(xs[-1], -90), (xs[0], -90)]
                layer = Image.new("1", (wide * 3, tall))
                for lap in (-2, -1, 0, 1, 2):
                    ImageDraw.Draw(layer).polygon(
                        [((x + 540 + lap * 360) * wide / 360, (90 - y) * tall / 180) for x, y in points],
                        fill=1)
                level = ImageChops.logical_xor(level, layer)
        level = level.convert("L").filter(ImageFilter.GaussianBlur(blur))
        soft += np.asarray(level, dtype=float)[:, wide : 2 * wide] / 5

    # Galactic to equatorial, J2000.
    turn = np.array([
        [-0.0548755604, -0.8734370902, -0.4838350155],
        [0.4941094279, -0.4448296300, 0.7469822445],
        [-0.8676661490, -0.1980763734, 0.4559837762],
    ]).T
    cells = bytearray()
    for i in range(ALONG):
        l = np.radians(i * 360 / ALONG)
        for j in range(ACROSS):
            b = np.radians(-REACH + j * 2 * REACH / (ACROSS - 1))
            x, y, z = turn @ [np.cos(b) * np.cos(l), np.cos(b) * np.sin(l), np.sin(b)]
            ra = np.degrees(np.arctan2(y, x))
            dec = np.degrees(np.arcsin(z))
            px = int((ra + 180) * wide / 360) % wide
            py = min(tall - 1, int((90 - dec) * tall / 180))
            edge = 1 - abs(j * 2 / (ACROSS - 1) - 1) ** 6  # nothing at the rim of the mesh
            cells.append(round(soft[py, px] * edge))

    def text(data):
        line = base64.b64encode(bytes(data)).decode()
        return "\n".join(f"    '{line[i:i + 92]}'" for i in range(0, len(line), 92))

    places = "\n".join(
        "  " + " ".join(f"{h}: {index[h]}," for h in WANTED[i : i + 8]) for i in range(0, len(WANTED), 8))
    licence = open(f"{folder}/../LICENSE", encoding="utf-8").read().strip()
    notice = "\n".join(f"// {l}".rstrip() for l in licence.splitlines())
    with open("lib/data/catalog/stars_data.dart", "w", encoding="utf-8") as out:
        out.write(f"""// Written by tool/build_sky.py. Do not edit by hand.
//
// Star positions, magnitudes and colours, and the shape of the Milky Way, from
// d3-celestial 0.7.35 (https://github.com/ofrohn/d3-celestial):
//
{notice}

/// How many stars [packedStars] holds.
const starCount = {len(rows)};

/// Six bytes a star, brightest first, base64: right ascension and declination
/// (J2000, 16 bits each, little end first), magnitude and B-V.
const packedStars =
{text(packed)};

/// Where a star stands in [packedStars], by its Hipparcos number. Only those
/// that a figure or a name needs.
const starPlaces = <int, int>{{
{places}
}};

/// The Milky Way: [milkyWayAlong] steps of galactic longitude, each with
/// [milkyWayAcross] steps of latitude from -[milkyWayReach] to +[milkyWayReach]
/// degrees. One byte of brightness each, base64.
const packedMilkyWay =
{text(cells)};
const milkyWayAlong = {ALONG};
const milkyWayAcross = {ACROSS};
const milkyWayReach = {REACH};
""")
    print(len(rows), "stars,", len(cells), "cells", file=sys.stderr)


def reference():
    """Altitude and azimuth without refraction, from astropy's own ephemeris."""
    import astropy.units as u
    from astropy.coordinates import AltAz, EarthLocation, SkyCoord, get_body
    from astropy.time import Time
    from astropy.utils import iers

    iers.conf.auto_download = False
    iers.conf.iers_degraded_accuracy = "warn"
    places = {"leh": (34.1526, 77.5771, 3500), "lohajung": (30.1, 79.6, 2330), "munnar": (10.0889, 77.0595, 1500)}
    times = ["2026-03-14 21:30", "2027-01-01 19:10", "2027-10-29 04:45", "2028-06-20 23:55", "2029-02-09 03:20",
             "2030-12-24 20:00"]
    fixed = {
        "polaris": SkyCoord("02h31m49.09s", "+89d15m50.8s"),
        "sirius": SkyCoord("06h45m08.92s", "-16d42m58.0s"),
        "canopus": SkyCoord("06h23m57.11s", "-52d41m44.4s"),
    }
    for place, (lat, lng, height) in places.items():
        at = EarthLocation(lat=lat * u.deg, lon=lng * u.deg, height=height * u.m)
        for clock in times:
            time = Time(clock + ":00") - 5.5 * u.hour
            frame = AltAz(obstime=time, location=at)
            for body in ["sun", "moon", "mercury", "venus", "mars", "jupiter", "saturn", *fixed]:
                c = fixed.get(body) or get_body(body, time, at)
                h = c.transform_to(frame)
                lit = ""
                if body == "moon":
                    sun = get_body("sun", time, at)
                    apart = sun.separation(c).rad
                    import numpy as np
                    i = np.arctan2(sun.distance.km * np.sin(apart), c.distance.km - sun.distance.km * np.cos(apart))
                    lit = f", {(1 + np.cos(i)) / 2:.3f}"
                print(f"  ('{place}', '{clock}', '{body}', {h.alt.deg:.3f}, {h.az.deg:.3f}{lit or ', null'}),")


if __name__ == "__main__":
    stars(sys.argv[2]) if sys.argv[1] == "stars" else reference()
