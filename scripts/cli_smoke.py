"""Exercise the native CLI through its executable entry point."""

import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]


def build_cli():
    subprocess.run(["moon", "build", "--target", "native", "--release", "--deny-warn"],
                   cwd=ROOT, check=True)
    output = ROOT / "_build/native/release/build/cmd/moonroadgeom"
    for name in ("moonroadgeom.exe", "moonroadgeom"):
        path = output / name
        if path.is_file():
            return path
    raise FileNotFoundError(f"native CLI executable missing under {output}")


def run(cli, *args, code=0, error=None):
    process = subprocess.run([str(cli), *map(str, args)], cwd=ROOT,
                             capture_output=True, encoding="utf-8")
    assert process.returncode == code, (args, process.returncode, process.stderr)
    if error is not None:
        assert error in process.stderr and not process.stdout, process.stderr
    else:
        assert not process.stderr, process.stderr
    return process.stdout


def smoke(cli):
    straight = ROOT / "testdata/straight.xodr"
    report = json.loads(run(cli, "inspect", straight))
    assert report["roads"] == [{"id": "1", "length": 30}]
    assert report["mode"] == "planar" and report["opendrive"] == "1.8"
    position = json.loads(run(cli, "query", straight, "1", "-1", "10"))
    assert position["center"] == {"x": 10, "y": -1.75}
    assert position["outer"] == {"x": 10, "y": -3.5}
    svg = ET.fromstring(run(cli, "export", straight, "svg", "10"))
    assert svg.get("data-mode") == "planar"
    assert {group.get("data-lane-id") for group in svg} == {"1", "-1"}
    exported = json.loads(run(cli, "export", straight, "json", 10))
    assert exported["schema_version"] == 1 and len(exported["spans"]) == 2
    for span in exported["spans"]:
        assert [point["s"] for point in span["points"]] == [0, 10, 20, 30]
    assert "query" in run(cli, "--help")
    run(cli, "query", straight, "1", 1, 31, code=1, error="InvalidStation")
    run(cli, "query", straight, "1", "abc", 1, code=2, error="lane ID")
    run(cli, "export", straight, "svg", 1, 3, code=1, error="LimitExceeded")
    run(cli, "export", straight, "pdf", code=2, error="format")
    run(cli, "inspect", ROOT / "testdata/unsupported.xodr",
        code=1, error="UnsupportedFeature")
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "车道.xodr"
        path.write_bytes(straight.read_bytes())
        assert json.loads(run(cli, "inspect", path))["roads"] == report["roads"]
        path.write_bytes(b"<OpenDRIVE>")
        run(cli, "inspect", path, code=1, error="XmlSyntax")
        with path.open("wb") as file:
            file.truncate(16 * 1024 * 1024 + 1)
        run(cli, "inspect", path, code=1, error="LimitExceeded")
        run(cli, "inspect", path.with_suffix(".missing"), code=1, error="InputError")
    print("Native CLI smoke tests passed")


if __name__ == "__main__":
    smoke(build_cli())
