///|
/// Parse a UTF-8 OpenDRIVE 1.8 or 1.4 map in planar mode.
pub fn parse_map(
  data : Bytes,
  limits~ : Limits = Limits::new(),
) -> RoadMap raise RoadError {
  let root = xml_document(data, limits)
  guard root.element.name == "OpenDRIVE" else {
    raise root.problem(InvalidLayout, "expected <OpenDRIVE>")
  }
  root.allow(["header", "road", "userData"])
  let header = root.one("header")
  header.allow(["geoReference", "userData"])
  let major = header.integer("revMajor")
  let minor = header.integer("revMinor")
  if major != 1 || (minor != 4 && minor != 8) {
    raise header.problem(
      UnsupportedVersion,
      "supported header revisions are 1.4 and 1.8",
    )
  }
  let nodes = root.members("road")
  if nodes.is_empty() {
    raise root.problem(MissingField, "expected at least one road")
  }
  if nodes.length() > limits.max_roads {
    raise root.problem(LimitExceeded, "road count limit exceeded")
  }
  let roads = []
  let by_id = Map([])
  for node in nodes {
    let id = node.require("id")
    guard id.trim().length() > 0 else {
      raise node.problem(InvalidValue, "road ID must be nonempty")
    }
    if by_id.contains(id) {
      let Failure(d) = node.problem(InvalidLayout, "duplicate road ID")
      raise Failure({ ..d, road_id: Some(id), })
    }
    let road = read_road(node, id) catch {
      Failure(d) => raise Failure({ ..d, road_id: Some(id), })
    }
    by_id[id] = roads.length()
    roads.push(road)
  }
  { minor, roads, by_id, }
}

///|
fn read_road(node : XmlNode, id : String) -> Road raise RoadError {
  node.allow([
    "planView", "lanes", "type", "elevationProfile", "lateralProfile", "link", "objects",
    "signals", "surface", "userData",
  ])
  if node.element.get("junction") is Some(value) && value != "-1" {
    raise node.problem(
      UnsupportedFeature,
      "junction roads are outside the planar subset",
    )
  }
  for child in node.children {
    if child.element.name == "link" || child.element.name == "surface" {
      child.empty()
    }
  }
  let length = node.number("length")
  if length <= 0.0 {
    raise node.problem(InvalidValue, "road length must be positive")
  }
  let plan = read_plan(node.one("planView"), length)
  let lanes = node.one("lanes")
  lanes.allow(["laneOffset", "laneSection", "userData"])
  let offsets = read_cubics(
    lanes.members("laneOffset"),
    "s",
    length,
    width=false,
  )
  let sections = []
  let nodes = lanes.members("laneSection")
  if nodes.is_empty() {
    raise lanes.problem(MissingField, "missing laneSection")
  }
  let starts = read_starts(nodes, "s", length, require_zero=true)
  for i, section in nodes {
    let s = starts[i]
    let end = if i + 1 < starts.length() { starts[i + 1] } else { length }
    sections.push(read_section(section, s, end - s))
  }
  { id, length, plan, offsets, sections, }
}

///|
fn read_plan(
  node : XmlNode,
  length : Double,
) -> Array[PlanSegment] raise RoadError {
  node.allow(["geometry", "userData"])
  let nodes = node.members("geometry")
  if nodes.is_empty() {
    raise node.problem(MissingField, "missing geometry")
  }
  let starts = read_starts(nodes, "s", length, require_zero=true)
  let plan = []
  for i, part in nodes {
    part.allow(["line", "arc", "userData"])
    let s = starts[i]
    let end = if i + 1 < starts.length() { starts[i + 1] } else { length }
    let authored_length = part.number("length")
    let span = end - s
    if authored_length <= 0.0 || (authored_length - span).abs() > 1.0e-6 {
      raise part.problem(
        InvalidLayout,
        "geometry length does not meet the next station",
      )
    }
    let shape = part.children.filter(fn(child) {
      child.element.name != "userData"
    })
    let curvature = match shape {
      [one] => {
        one.empty()
        if one.element.name == "arc" {
          let k = one.number("curvature")
          if k == 0.0 {
            raise one.problem(InvalidValue, "arc curvature must be nonzero")
          }
          k
        } else {
          0.0
        }
      }
      _ =>
        raise part.problem(
          InvalidLayout,
          "geometry must have exactly one shape",
        )
    }
    let x = part.number("x")
    let y = part.number("y")
    let heading = part.number("hdg")
    if !finite(heading + curvature * span) ||
      !finite(x.abs() + span) ||
      !finite(y.abs() + span) {
      raise part.problem(InvalidValue, "geometry exceeds floating-point range")
    }
    plan.push({ s, x, y, heading, length: span, curvature, })
  }
  plan
}

///|
fn read_starts(
  nodes : Array[XmlNode],
  field : String,
  end : Double,
  require_zero~ : Bool,
) -> Array[Double] raise RoadError {
  let starts = []
  let mut previous = -1.0
  for i, node in nodes {
    let start = node.number(field)
    if start < 0.0 ||
      start >= end ||
      start <= previous ||
      (i == 0 && require_zero && start != 0.0) {
      raise node.problem(
        InvalidLayout,
        "invalid or unordered breakpoint \{field}",
      )
    }
    starts.push(start)
    previous = start
  }
  starts
}

///|
fn read_section(
  node : XmlNode,
  s : Double,
  span : Double,
) -> LaneSection raise RoadError {
  node.allow(["left", "center", "right", "userData"])
  if node.element.get("singleSide") is Some(v) && v != "false" && v != "0" {
    raise node.problem(
      UnsupportedFeature,
      "singleSide lane sections are unsupported",
    )
  }
  let center = node.one("center")
  center.allow(["lane", "userData"])
  let zero = center.one("lane")
  if zero.integer("id") != 0 {
    raise zero.problem(InvalidLayout, "center must contain lane 0")
  }
  allow_lane(zero, center=true)
  let left = read_side(node, "left", 1, span)
  let right = read_side(node, "right", -1, span)
  { s, left, right, }
}

///|
fn allow_lane(node : XmlNode, center~ : Bool) -> Unit raise RoadError {
  let tags = [
    "link", "roadMark", "material", "speed", "access", "height", "rule", "userData",
  ]
  if !center {
    tags.push("width")
  }
  node.allow(tags)
  for link in node.members("link") {
    link.empty()
  }
}

///|
fn read_side(
  parent : XmlNode,
  tag : String,
  sign : Int32,
  span : Double,
) -> Array[Lane] raise RoadError {
  let nodes = match parent.members(tag) {
    [] => return []
    [side] => {
      side.allow(["lane", "userData"])
      side.members("lane")
    }
    _ => raise parent.problem(InvalidLayout, "duplicate <\{tag}> lane group")
  }
  let index = Map([])
  for node in nodes {
    let id = node.integer("id")
    let widths = read_lane(node, id, sign, nodes.length(), span) catch {
      Failure(d) => raise Failure({ ..d, lane_id: Some(id), })
    }
    if index.contains(id) {
      let Failure(d) = node.problem(InvalidLayout, "duplicate lane ID")
      raise Failure({ ..d, lane_id: Some(id), })
    }
    index[id] = { id, widths, }
  }
  Array::makei(nodes.length(), fn(i) { index[(i + 1) * sign] })
}

///|
fn read_lane(
  node : XmlNode,
  id : Int32,
  sign : Int32,
  count : Int32,
  span : Double,
) -> Array[Cubic] raise RoadError {
  if id == 0 || id < -count || id > count || id * sign <= 0 {
    raise node.problem(
      InvalidLayout,
      "lane IDs must be contiguous from the center on their own side",
    )
  }
  allow_lane(node, center=false)
  let widths = node.members("width")
  if widths.is_empty() {
    raise node.problem(MissingField, "lane has no width records")
  }
  read_cubics(widths, "sOffset", span, width=true)
}

///|
fn read_cubics(
  nodes : Array[XmlNode],
  field : String,
  end : Double,
  width~ : Bool,
) -> Array[Cubic] raise RoadError {
  let starts = read_starts(nodes, field, end, require_zero=width)
  let records = []
  for i, node in nodes {
    node.empty()
    let start = starts[i]
    let limit = if i + 1 < starts.length() { starts[i + 1] } else { end }
    let record = {
      start,
      a: node.number("a"),
      b: node.number("b"),
      c: node.number("c"),
      d: node.number("d"),
    }
    validate_cubic(node, record, limit - start, width~)
    records.push(record)
  }
  records
}

///|
fn validate_cubic(
  node : XmlNode,
  record : Cubic,
  span : Double,
  width~ : Bool,
) -> Unit raise RoadError {
  // Express the derivative in normalized distance to avoid large powers of s.
  let b = record.b * span
  let c = record.c * span * span
  let d = record.d * span * span * span
  if !finite(record.a.abs() + b.abs() + c.abs() + d.abs()) {
    raise node.problem(InvalidValue, "cubic exceeds floating-point range")
  }
  if !width {
    return
  }
  let scale = b.abs().max(c.abs()).max(d.abs())
  let candidates = [0.0, 1.0]
  if scale > 0.0 {
    let qa = 3.0 * (d / scale)
    let qb = 2.0 * (c / scale)
    let qc = b / scale
    if qa == 0.0 {
      if qb != 0.0 {
        candidates.push(-qc / qb)
      }
    } else {
      let discriminant = qb * qb - 4.0 * qa * qc
      if discriminant >= 0.0 {
        let root = discriminant.sqrt()
        let q = -0.5 * (qb + (if qb < 0.0 { -root } else { root }))
        if q == 0.0 {
          candidates.push(-qb / (2.0 * qa))
        } else {
          candidates.push(q / qa)
          candidates.push(qc / q)
        }
      }
    }
  }
  for u in candidates {
    if u >= 0.0 && u <= 1.0 && record.at(span * u) < 0.0 {
      raise node.problem(
        InvalidValue,
        "lane width becomes negative within its interval",
      )
    }
  }
}
