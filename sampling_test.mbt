///|
test "sampling preserves both sides of a width jump" {
  let xml = sections_xml.replace(
    old="a=\"3\" b=\"0.2\"",
    new="a=\"4\" b=\"0.2\"",
  )
  let spans = @moonroadgeom.sample_lane(map_text(xml), "1", 1, max_step=7)
  assert_eq(spans.length(), 3)
  let before = spans[0].points
  let after = spans[1].points
  metres(before[before.length() - 1].s, 10)
  metres(before[before.length() - 1].width, 3)
  metres(after[0].s, 10)
  metres(after[0].width, 4)
  metres(spans[2].points[0].width, 5)
  assert_eq(spans[2].points[0].section_index, 1)
}

///|
test "inner lane width breakpoint splits outer lane" {
  let spans = @moonroadgeom.sample_lane(
    map_text(sections_xml),
    "1",
    2,
    max_step=5,
  )
  assert_eq(spans.length(), 2)
  metres(spans[1].points[0].s, 10)
  metres(spans[1].points[0].inner.y, 5)
  metres(spans[1].points[2].s, 20)
}

///|
test "maximum sample spacing and terminal station" {
  let spans = @moonroadgeom.sample_lane(
    map_text(straight_xml),
    "1",
    -1,
    max_step=7,
  )
  let points = spans[0].points
  assert_eq(points.length(), 6)
  metres(points[0].s, 0)
  metres(points[5].s, 30)
  for i in 1..<points.length() {
    assert_true(points[i].s - points[i - 1].s <= 7)
  }
}

///|
test "sampling does not bridge a section boundary" {
  let spans = @moonroadgeom.sample_lane(
    map_text(sections_xml),
    "1",
    -1,
    max_step=20,
  )
  assert_eq(spans.length(), 2)
  metres(spans[0].points[1].s, 20)
  metres(spans[0].points[1].outer.y, -1)
  metres(spans[1].points[0].s, 20)
  metres(spans[1].points[0].outer.y, 0)
}

///|
test "sample budget bounds work before filling the points array" {
  let result = Ok(
    @moonroadgeom.sample_lane(
      map_text(straight_xml),
      "1",
      1,
      max_step=0.000000000000001,
      limits=@moonroadgeom.Limits::new(max_samples=4),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(@moonroadgeom.Failure({ code: LimitExceeded, .. })))
}

///|
test "invalid sampling step" {
  let result = Ok(
    @moonroadgeom.sample_lane(map_text(straight_xml), "1", 1, max_step=0),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(@moonroadgeom.Failure({ code: InvalidValue, .. })))
}

///|
test "global export budget across roads and lanes" {
  let result = Ok(
    @moonroadgeom.export_svg(
      map_text(arcs_xml),
      max_step=100,
      limits=@moonroadgeom.Limits::new(max_samples=7),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(@moonroadgeom.Failure({ code: LimitExceeded, .. })))
}

///|
test "SVG escapes road IDs and emits local planar metadata" {
  let xml = model_xml.replace(
    old="id=\"a\"",
    new="id=\"r&amp;&quot;&lt;&gt;&apos;\"",
  )
  let svg = @moonroadgeom.export_svg(map_text(xml), max_step=20)
  assert_true(svg.contains("data-road-id=\"r&amp;&quot;&lt;&gt;&apos;\""))
  assert_true(svg.contains("data-mode=\"planar\""))
  assert_true(svg.contains("data-section-index=\"0\""))
  assert_true(svg.contains("20,-3.5"))
}

///|
test "JSON carries map axes and endpoint metadata" {
  let json = @moonroadgeom.export_json(map_text(straight_xml), max_step=30).stringify()
  assert_true(json.contains("\"schema_version\":1"))
  assert_true(json.contains("\"coordinate_system\":\"map-local-xy-metres\""))
  assert_true(json.contains("\"lane_id\":-1"))
  assert_true(json.contains("\"section_index\":0"))
  assert_true(json.contains("\"s\":30"))
  assert_true(json.contains("\"y\":-3.5"))
}
