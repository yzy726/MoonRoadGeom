"""Compare 24 positions on the upstream map using the esmini RoadManager ABI."""

import argparse
import ctypes as c
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
from urllib.request import urlopen
from zipfile import ZipFile
import xml.etree.ElementTree as ET

from cli_smoke import ROOT, build_cli, run

METADATA = json.loads((ROOT / "testdata/esmini.json").read_text(encoding="utf-8"))
STATIONS = (0, 7.125, 50.5, 125.25, 250.625, 499.75)
LANES = (-2, -1, 1, 2)
TOLERANCE = 0.01


class PositionData(c.Structure):
    # Layout from the pinned release's esminiRMLib.hpp.
    _fields_ = [(name, c.c_float) for name in ("x", "y", "z", "h", "p", "r", "h_relative")]
    _fields_ += [("road_id", c.c_uint32), ("junction_id", c.c_uint32),
                 ("lane_id", c.c_int), ("lane_offset", c.c_float), ("s", c.c_float)]


def checked_asset(path, source, expected, download):
    if not path.exists() and download:
        temporary = path.with_suffix(path.suffix + ".part")
        with urlopen(source, timeout=60) as response, temporary.open("wb") as file:
            shutil.copyfileobj(response, file)
        temporary.replace(path)
    if not path.is_file():
        raise FileNotFoundError(f"expected {path}; run with --download to fetch {source}")
    with path.open("rb") as file:
        actual = hashlib.file_digest(file, "sha256").hexdigest()
    if actual != expected:
        raise ValueError(f"SHA-256 mismatch for {path}: {actual}, expected {expected}")
    return path


def library_function(lib, name, inputs, output=c.c_int):
    function = getattr(lib, name)
    function.argtypes = inputs
    function.restype = output
    return function


def reference_positions(library_path, map_path, output_dir):
    lib = c.CDLL(str(library_path))
    initialize = library_function(lib, "RM_Init", [c.c_char_p])
    close = library_function(lib, "RM_Close", [])
    logfile = library_function(lib, "RM_SetLogFilePath", [c.c_char_p], None)
    create = library_function(lib, "RM_CreatePosition", [])
    road_from_id = library_function(lib, "RM_GetRoadIdFromString", [c.c_char_p], c.c_uint32)
    set_lane = library_function(lib, "RM_SetLanePosition",
                                [c.c_int, c.c_uint32, c.c_int, c.c_float, c.c_float, c.c_bool])
    get = library_function(lib, "RM_GetPositionData", [c.c_int, c.POINTER(PositionData)])
    logfile(os.fsencode(output_dir / "esmini.log"))
    assert initialize(os.fsencode(map_path)) == 0, "esmini could not load the original map"
    try:
        road = road_from_id(b"1")
        assert road != 0xFFFFFFFF, "esmini could not find authored road ID 1"
        handle = create()
        assert handle >= 0
        references = {}
        for station in STATIONS:
            for lane in LANES:
                position = PositionData()
                assert set_lane(handle, road, lane, 0.0, station, False) >= 0
                assert get(handle, c.byref(position)) == 0
                assert (position.road_id, position.lane_id, position.s) == (road, lane, station)
                references[lane, station] = (position.x, position.y)
        return references
    finally:
        close()


def compare(cli, out, download):
    out.mkdir(parents=True, exist_ok=True)
    system = platform.system()
    asset = METADATA["assets"][system]
    map_path = checked_asset(out / METADATA["map"], METADATA["source"],
                             METADATA["sha256"], download)
    base = METADATA["release"].replace("/tag/", "/download/")
    archive = checked_asset(out / asset["archive"], f"{base}/{asset['archive']}",
                            asset["sha256"], download)
    # Extract one known library from the hash-verified official archive.
    with ZipFile(archive) as binary:
        library_path = Path(binary.extract(asset["library"], out))
    map_path = map_path.resolve()
    reference = reference_positions(library_path.resolve(), map_path, out)
    inspect = json.loads(run(cli, "inspect", map_path))
    assert inspect["opendrive"] == "1.4" and inspect["roads"] == [{"id": "1", "length": 500}]
    measurements = []
    for (lane, station), expected in reference.items():
        result = json.loads(run(cli, "query", map_path, "1", lane, station))
        actual = result["center"]["x"], result["center"]["y"]
        error = math.dist(actual, expected)
        assert math.isfinite(error) and error <= TOLERANCE, (lane, station, actual, expected, error)
        measurements.append({"road_id": "1", "lane_id": lane, "s": station,
                             "esmini_xy": expected, "moonroadgeom_xy": actual, "error_m": error})
    svg = run(cli, "export", map_path, "svg", 10)
    assert {int(g.get("data-lane-id")) for g in ET.fromstring(svg)} == {-3, -2, -1, 1, 2, 3}
    (out / "straight_500m.svg").write_text(svg, encoding="utf-8")
    maximum = max(record["error_m"] for record in measurements)
    report = {"esmini_version": METADATA["version"], "map_sha256": METADATA["sha256"],
              "binary_sha256": asset["sha256"], "target": system, "tolerance_m": TOLERANCE,
              "max_error_m": maximum, "positions": measurements}
    (out / "esmini-comparison.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"esmini {METADATA['version']}: {len(measurements)} poses, max error {maximum:.9g} m")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / ".artifacts")
    parser.add_argument("--download", action="store_true")
    args = parser.parse_args()
    compare(build_cli(), args.out.resolve(), args.download)
