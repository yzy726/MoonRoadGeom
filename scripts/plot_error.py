"""Measure SVG polyline error against high-density analytic circle samples."""

import bisect
import json
import math
from pathlib import Path
import xml.etree.ElementTree as ET

from cli_smoke import ROOT, build_cli, run

STEPS = 8192
MAX_STEP = 1.0
RADIUS = 20.0
LENGTH = RADIUS * math.pi / 2.0
SVG_NS = {"svg": "http://www.w3.org/2000/svg"}


def chord_distance(point, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length_squared = dx * dx + dy * dy
    t = ((point[0] - a[0]) * dx + (point[1] - a[1]) * dy) / length_squared
    t = max(0.0, min(t, 1.0))
    return math.dist(point, (a[0] + t * dx, a[1] + t * dy))


def measure(cli):
    fixture = ROOT / "testdata/arcs.xodr"
    coordinates = json.loads(run(cli, "export", fixture, "json", MAX_STEP))
    svg = ET.fromstring(run(cli, "export", fixture, "svg", MAX_STEP))
    assert len(svg) == len(coordinates["spans"]) == 4
    results = []
    for span, group in zip(coordinates["spans"], svg, strict=True):
        road_id = span["road_id"]
        lane_id = span["lane_id"]
        assert group.get("data-road-id") == road_id and int(group.get("data-lane-id")) == lane_id
        curvature_sign = 1 if road_id == "left" else -1
        stations = [p["s"] for p in span["points"]]
        assert stations[0] == 0 and abs(stations[-1] - LENGTH) <= 1e-12
        for line, offset in (("inner", 0.0), ("center", 1.75 * lane_id), ("outer", 3.5 * lane_id)):
            polyline = group.find(f"svg:polyline[@class='{line}']", SVG_NS)
            assert polyline is not None
            svg_points = [tuple(map(float, p.split(","))) for p in polyline.get("points").split()]
            points = [(x, -y) for x, y in svg_points]
            assert len(points) == len(stations)
            radius = RADIUS - curvature_sign * offset
            maximum = 0.0
            for i in range(STEPS + 1):
                s = LENGTH * i / STEPS
                angle = math.pi / 2.0 * i / STEPS
                model = radius * math.sin(angle), curvature_sign * (RADIUS - radius * math.cos(angle))
                chord = min(bisect.bisect_right(stations, s) - 1, len(points) - 2)
                maximum = max(maximum, chord_distance(model, points[chord], points[chord + 1]))
            bound = radius * (1 - math.cos(MAX_STEP / (2 * RADIUS)))
            assert maximum <= bound + 1e-9, (road_id, lane_id, line, maximum, bound)
            results.append({"road_id": road_id, "lane_id": lane_id, "line": line,
                            "max_error_m": maximum, "bound_m": bound})
    out = ROOT / ".artifacts"
    out.mkdir(exist_ok=True)
    report = {"max_step_m": MAX_STEP, "points_per_line": STEPS + 1,
              "max_error_m": max(row["max_error_m"] for row in results), "lines": results}
    (out / "plot-error.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"SVG maximum observed chord deviation: {report['max_error_m']:.9g} m")


if __name__ == "__main__":
    measure(build_cli())
