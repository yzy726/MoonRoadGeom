# MoonRoadGeom

MoonBit 平面 OpenDRIVE 车道几何库和原生 CLI。加载 UTF-8 `.xodr` 后，可按道路 ID、车道 ID 和参考线里程查询车道中心及内外边界，也可导出带分段标识的 SVG 或 JSON。

## 从地图查询和导出

~~~sh
moon run --target native cmd/moonroadgeom -- inspect testdata/straight.xodr
moon run --target native cmd/moonroadgeom -- query testdata/straight.xodr 1 -1 10
moon run --target native cmd/moonroadgeom -- export testdata/straight.xodr svg > straight.svg
~~~

直道示例在 `s = 10` 米处返回右车道中心 `(10, -1.75)` 和外边界 `(10, -3.5)`。查询返回 JSON，输出坐标使用地图局部 x/y 米制。导出可追加最大采样步长（米）和采样位置预算，默认分别为 `1` 和 `200000`。

~~~text
moonroadgeom inspect FILE
moonroadgeom query FILE ROAD_ID LANE_ID S
moonroadgeom export FILE svg|json [MAX_STEP [MAX_SAMPLES]]
~~~

CLI 成功返回 0，输入或计算失败返回 1，命令参数有误返回 2。错误写入 stderr。库支持 native 和 JS，CLI 支持 native。

## MoonBit 应用

在 `moon.pkg` 导入 `"Ag108/moonroadgeom" @road`。地图字节来自应用的文件读取层或宿主。

~~~moonbit
fn locate_lane(xodr : Bytes) -> @road.LanePosition raise @road.RoadError {
  let map = @road.parse_map(xodr)
  @road.lane_position(map, "1", -1, 10.0)
}
~~~

重复查询可以复用同一个 `RoadMap`。参考线查询使用 `reference_position`，绘图可使用 `sample_lane`、`export_svg` 或 `export_json`。从本地发行包构建独立项目可运行 `python scripts/consumer.py`。

## 示例

| 场景 | 命令 |
| --- | --- |
| 直道左右车道 | `moon run --target native cmd/moonroadgeom -- query testdata/straight.xodr 1 -1 10` |
| 正负曲率 | `moon run --target native cmd/moonroadgeom -- query testdata/arcs.xodr right -1 31.41592653589793` |
| 宽度和车道段断点 | `moon run --target native cmd/moonroadgeom -- query testdata/sections.xodr 1 1 20` |
| esmini 原始地图与 SVG | `python scripts/esmini_compare.py --download` |
| 不支持的几何类型 | `moon run --target native cmd/moonroadgeom -- inspect testdata/unsupported.xodr` |

`python scripts/examples.py` 可复跑自建地图示例。esmini 脚本下载固定发布版本，并输出 `.artifacts/straight_500m.svg` 和逐点对照 JSON。`python scripts/consumer.py --esmini .artifacts/straight_500m.xodr` 从独立项目运行该地图。

[格式支持范围](docs/SUPPORT.md) · [坐标与采样约定](docs/GEOMETRY.md) · [Apache-2.0 许可证](LICENSE)
