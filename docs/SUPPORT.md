# OpenDRIVE 支持范围

| 部分 | MoonRoadGeom 0.1.0 |
| --- | --- |
| XML | UTF-8 XML 1.0，无命名空间的 OpenDRIVE 几何元素。XML 声明可选。 |
| 版本 | header 的 `revMajor=1`，`revMinor=8` 或 `4`。基于 1.8.1 平面子集，1.4 兼容范围以 esmini 直道的实际元素组合为准。 |
| 道路 | 保留原始字符串 ID，支持多条独立道路，几何里程从 0 连续覆盖到道路长。 |
| 参考线 | 同一条道路可混合多个 `line` 和 `arc`。拒绝 `spiral`、`poly3`、`paramPoly3` 等未实现形状。 |
| 车道 | 完整 `laneSection`，车道 0，连续的正负车道编号，分段三次 `width` 和 `laneOffset`。拒绝 `singleSide`、`border` 表达和显式拓扑。 |
| 平面附属信息 | 保留源地图的局部 x/y 方向。忽略 `geoReference`、高程、超高、横向道路剖面、标线、对象、信号和其他列入支持范围的附属元数据。 |
| 连接 | 支持普通独立道路和空 `link` 容器。含接续关系、路口或外部路面数据的输入返回 `UnsupportedFeature`。 |

解析使用 [Milky2018/xml 0.6.1](https://mooncakes.io/docs/Milky2018/xml@0.6.1)，许可证为 Apache-2.0。输入默认上限为 16 MiB、250000 个元素、64 层、每个名字或值 65536 个 UTF-16 代码单元及 10000 条道路。禁用 DTD 和外部实体。

公开地图和 esmini 二进制由对照脚本从上游获取。仓库只保存来源、版本和 SHA-256。esmini 项目使用 MPL-2.0，地图按其上游来源下载使用。MoonRoadGeom 自建地图和库代码使用本项目许可证，原生文件适配器沿用 Apache-2.0 的 MoonEdifact 实现。 [样例来源与校验值](../testdata/esmini.json) · [esmini 发行版](https://github.com/esmini/esmini/releases/tag/v2.59.0)
