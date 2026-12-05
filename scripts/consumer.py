"""Run the public API from an independent project using the packed module."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
from zipfile import ZipFile

from cli_smoke import ROOT

MODULE = "Ag108/moonroadgeom"
VERSION = "0.2.0"
TARGETS = ("native", "js")
PACKAGE = ROOT / "_build/publish" / f"{MODULE.replace('/', '-')}-{VERSION}.zip"
PUBLIC_MARKDOWN = {"README.md", "README.mbt.md", "docs/SUPPORT.md", "docs/GEOMETRY.md"}
TEST_SOURCE = r'''
///|
test "consumer: query map-local center and outer edge" {
  let map = @road.parse_map(@utf8.encode(fixture[:]))
  let p = @road.lane_position(map, "1", -1, 10)
  assert_true((p.center.x - 10.0).abs() <= 1.0e-6)
  assert_true((p.center.y + expected_width / 2.0).abs() <= 1.0e-6)
  assert_true((p.outer.y + expected_width).abs() <= 1.0e-6)
}

///|
test "consumer: sample and export a planar SVG" {
  let map = @road.parse_map(@utf8.encode(fixture[:]))
  let sections = @road.sample_lane(map, "1", -1, max_step=10.0)
  assert_eq(sections[0].points[0].s, 0.0)
  assert_eq(sections[0].points[sections[0].points.length() - 1].s, map.road_length("1").unwrap())
  let svg = @road.export_svg(map, max_step=10.0)
  assert_true(svg.contains("data-lane-id=\"-1\""))
  assert_true(svg.contains("data-mode=\"planar\""))
}
'''


def unpack_release(source):
    subprocess.run(["moon", "package"], cwd=ROOT, check=True)
    with ZipFile(PACKAGE) as archive:
        files = set(archive.namelist())
        required = {
            "README.md", "README.mbt.md", "LICENSE",
            "moon.mod", "moon.pkg", "pkg.generated.mbti",
            "cmd/moonroadgeom/io.mbt", "cmd/moonroadgeom/io.c",
        }
        assert required <= files
        assert archive.read("LICENSE") == (ROOT / "LICENSE").read_bytes()
        for name in ("cmd/moonroadgeom/io.mbt", "cmd/moonroadgeom/io.c"):
            header = "\n".join(archive.read(name).decode("utf-8").splitlines()[:8])
            assert "Modified by MoonRoadGeom" in header, name
            assert "SPDX-License-Identifier: Apache-2.0" in header, name
            assert "f21e579ca54480f795fb4caf422738b461d956b7" in header, name
            assert "Changes:" in header, name
        assert {name for name in files if name.endswith(".md")} <= PUBLIC_MARKDOWN
        assert not any(name.startswith((".agents/", ".codex/", ".artifacts/", ".agent-workplace/"))
                       for name in files)
        archive.extractall(source)


def check_consumer(args, workspace):
    project = workspace / "consumer"
    project.mkdir()
    if not args.registry:
        unpack_release(workspace / "source")
        (workspace / "moon.work").write_text(
            'members = ["./source", "./consumer"]\n', encoding="utf-8")
    (project / "moon.mod").write_text(
        f'name = "local/road_consumer"\nversion = "0.0.0"\n'
        f'import {{ "{MODULE}@{VERSION}" }}\n', encoding="utf-8")
    (project / "moon.pkg").write_text(
        f'import {{ "{MODULE}" @road, "moonbitlang/core/encoding/utf8" @utf8 }} for "test"\n'
        'supported_targets = "+native+js"\n', encoding="utf-8")
    fixture = args.esmini or ROOT / "testdata/straight.xodr"
    if args.esmini:
        expected = json.loads((ROOT / "testdata/esmini.json").read_text(encoding="utf-8"))
        assert hashlib.sha256(fixture.read_bytes()).hexdigest() == expected["sha256"]
    source = ["///|", "let fixture : String ="]
    source.extend(f"  #|{line}" for line in fixture.read_text(encoding="utf-8").splitlines())
    width = 3.07 if args.esmini else 3.5
    source.append(f"\n///|\nlet expected_width : Double = {width}\n")
    source.append(TEST_SOURCE)
    (project / "consumer_test.mbt").write_text("\n".join(source), encoding="utf-8")
    for target in args.target or TARGETS:
        result = subprocess.run(["moon", "test", "--target", target, "--deny-warn", str(project)], cwd=project,
                                check=True, capture_output=True, encoding="utf-8")
        assert "Total tests: 2, passed: 2, failed: 0" in result.stdout, result.stdout
        origin = "Mooncakes" if args.registry else "local distribution ZIP"
        print(f"Independent {target} consumer passed with {origin} and {fixture.name}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", action="append", choices=TARGETS)
    parser.add_argument("--registry", action="store_true", help="Use Mooncakes after publication")
    parser.add_argument("--esmini", type=Path, help="Use the original straight_500m.xodr fixture")
    args = parser.parse_args()
    build = ROOT / "_build"
    build.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="consumer-", dir=build) as temporary:
        try:
            check_consumer(args, Path(temporary))
        except subprocess.CalledProcessError as error:
            if error.stdout:
                print(error.stdout)
            if error.stderr:
                print(error.stderr)
            raise
