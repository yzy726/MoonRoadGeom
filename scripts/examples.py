"""Run the synthetic examples from the README through the native executable."""

import json
import math

from cli_smoke import ROOT, build_cli, run


def coordinates(cli, fixture, road, lane, station, expected):
    result = json.loads(run(cli, "query", ROOT / "testdata" / fixture, road, lane, station))
    point = result["center"]
    assert math.dist((point["x"], point["y"]), expected) <= 1.0e-6, result


if __name__ == "__main__":
    cli = build_cli()
    coordinates(cli, "straight.xodr", "1", 1, 10, (10, 1.75))
    coordinates(cli, "straight.xodr", "1", -1, 10, (10, -1.75))
    print("Straight lane example passed")
    coordinates(cli, "arcs.xodr", "left", 1, math.pi * 10, (18.25, 20))
    coordinates(cli, "arcs.xodr", "right", -1, math.pi * 10, (18.25, -20))
    print("Signed arc example passed")
    coordinates(cli, "sections.xodr", "1", 1, 9, (9, 3.35))
    coordinates(cli, "sections.xodr", "1", 1, 10, (10, 3.5))
    coordinates(cli, "sections.xodr", "1", 1, 20, (20, 5.5))
    print("Lane section and width example passed")
    run(cli, "inspect", ROOT / "testdata/unsupported.xodr", code=1, error="UnsupportedFeature")
    print("Structured diagnostic example passed")
