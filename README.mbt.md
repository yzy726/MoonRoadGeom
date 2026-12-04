# Ag108/moonroadgeom

MoonBit 平面 OpenDRIVE 车道几何库。支持 native 和 JS，可查询直线、圆弧及分段车道的参考线位姿、车道中心和内外边界，也可采样导出 SVG 或 JSON。坐标采用源地图局部 x/y 米制，`s` 沿道路参考线计量。

在调用方的 `moon.pkg` 导入 `"Ag108/moonroadgeom" @road`，将 UTF-8 OpenDRIVE 文件字节传给 `parse_map`。每次加载可服务多个位置查询。下例构造一条宽 3.5 米的右车道，并断言 `s = 10` 米处的坐标。

```mbt check
///|
test "README: query a straight lane" {
  let source =
    #|<OpenDRIVE>
    #|  <header revMajor="1" revMinor="8"/>
    #|  <road id="1" length="30" junction="-1">
    #|    <planView>
    #|      <geometry s="0" x="0" y="0" hdg="0" length="30"><line/></geometry>
    #|    </planView>
    #|    <lanes>
    #|      <laneSection s="0">
    #|        <center><lane id="0" type="none"/></center>
    #|        <right>
    #|          <lane id="-1" type="driving">
    #|            <width sOffset="0" a="3.5" b="0" c="0" d="0"/>
    #|          </lane>
    #|        </right>
    #|      </laneSection>
    #|    </lanes>
    #|  </road>
    #|</OpenDRIVE>
  let map = @moonroadgeom.parse_map(@utf8.encode(source[:]))
  let lane = @moonroadgeom.lane_position(map, "1", -1, 10.0)
  assert_eq(lane.center.x, 10.0)
  assert_eq(lane.center.y, -1.75)
  assert_eq(lane.outer.y, -3.5)
}
```

`reference_position` 直接求值参考线，`sample_lane` 按内部断点划分折线，`export_svg` 和 `export_json` 导出整张地图。解析失败或查询越界时抛出带上下文的 `RoadError`。文件读取和 CLI 示例见 [项目 README](README.md)，输入约定见 [支持范围](docs/SUPPORT.md)。
