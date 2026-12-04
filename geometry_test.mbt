///|
fn map_text(text : String) -> @moonroadgeom.RoadMap raise {
  @moonroadgeom.parse_map(@utf8.encode(text[:]))
}

///|
fn metres(actual : Double, expected : Double) -> Unit raise {
  assert_true(
    (actual - expected).abs() <= 1.0e-6,
    msg="expected \{expected}, got \{actual}",
  )
}

///|
fn check_y(
  map : @moonroadgeom.RoadMap,
  lane : Int32,
  s : Double,
  x : Double,
  y : Double,
  inner : Double,
  outer : Double,
  width : Double,
) -> Unit raise {
  let p = @moonroadgeom.lane_position(map, "a", lane, s)
  metres(p.center.x, x)
  metres(p.center.y, y)
  metres(p.inner.y, inner)
  metres(p.outer.y, outer)
  metres(p.width, width)
}

///|
test "straight left" {
  check_y(map_text(model_xml), 1, 10, 10, 1.75, 0, 3.5, 3.5)
}

///|
test "straight origin" {
  check_y(map_text(model_xml), 1, 0, 0, 1.75, 0, 3.5, 3.5)
}

///|
test "straight terminal" {
  check_y(map_text(model_xml), 1, 20, 20, 1.75, 0, 3.5, 3.5)
}

///|
test "fractional station" {
  check_y(map_text(model_xml), 1, 10.125, 10.125, 1.75, 0, 3.5, 3.5)
}

///|
let arcs_xml : String = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OpenDRIVE>\n  <header revMajor=\"1\" revMinor=\"8\"/>\n  <road id=\"left\" length=\"31.41592653589793\" junction=\"-1\">\n    <planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"31.41592653589793\"><arc curvature=\"0.05\"/></geometry></planView>\n    <lanes>\n      <laneSection s=\"0\">\n        <left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left>\n        <center><lane id=\"0\" type=\"none\"/></center>\n        <right><lane id=\"-1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></right>\n      </laneSection></lanes>\n  </road>\n  <road id=\"right\" length=\"31.41592653589793\" junction=\"-1\">\n    <planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"31.41592653589793\"><arc curvature=\"-0.05\"/></geometry></planView>\n    <lanes>\n      <laneSection s=\"0\">\n        <left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left>\n        <center><lane id=\"0\" type=\"none\"/></center>\n        <right><lane id=\"-1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></right>\n      </laneSection></lanes>\n  </road>\n</OpenDRIVE>"

///|
let sections_xml : String = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OpenDRIVE>\n  <header revMajor=\"1\" revMinor=\"8\"/>\n  <road id=\"1\" length=\"40\" junction=\"-1\">\n    <planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"40\"><line/></geometry></planView>\n    <lanes>\n      <laneOffset s=\"0\" a=\"1\" b=\"0.1\" c=\"0\" d=\"0\"/>\n      <laneOffset s=\"20\" a=\"3\" b=\"0\" c=\"0\" d=\"0\"/>\n      <laneSection s=\"0\">\n        <left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"2\" b=\"0.1\" c=\"0\" d=\"0\"/><width sOffset=\"10\" a=\"3\" b=\"0.2\" c=\"0\" d=\"0\"/></lane><lane id=\"2\" type=\"driving\"><width sOffset=\"0\" a=\"1\" b=\"0\" c=\"0\" d=\"0\"/></lane></left>\n        <center><lane id=\"0\" type=\"none\"/></center>\n        <right><lane id=\"-1\" type=\"driving\"><width sOffset=\"0\" a=\"4\" b=\"0\" c=\"0\" d=\"0\"/></lane></right>\n      </laneSection>\n      <laneSection s=\"20\">\n        <left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left>\n        <center><lane id=\"0\" type=\"none\"/></center>\n        <right><lane id=\"-1\" type=\"driving\"><width sOffset=\"0\" a=\"3\" b=\"0\" c=\"0\" d=\"0\"/></lane></right>\n      </laneSection></lanes>\n  </road>\n</OpenDRIVE>"

///|
let straight_xml : String = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OpenDRIVE>\n  <header revMajor=\"1\" revMinor=\"8\"/>\n  <road id=\"1\" length=\"30\" junction=\"-1\">\n    <planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"30\"><line/></geometry></planView>\n    <lanes>\n      <laneSection s=\"0\">\n        <left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left>\n        <center><lane id=\"0\" type=\"none\"/></center>\n        <right><lane id=\"-1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></right>\n      </laneSection></lanes>\n  </road>\n</OpenDRIVE>"

///|
test "left arc lane -1 fraction 0.5" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "left",
    -1,
    15.707963267948966,
  )
  metres(p.center.x, 15.379572490807407)
  metres(p.center.y, 4.620427509192591)
  metres(p.inner.x, 14.14213562373095)
  metres(p.inner.y, 5.857864376269049)
  metres(p.outer.x, 16.617009357883866)
  metres(p.outer.y, 3.3829906421161327)
}

///|
test "left arc lane -1 fraction 1" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "left",
    -1,
    31.41592653589793,
  )
  metres(p.center.x, 21.75)
  metres(p.center.y, 19.999999999999996)
  metres(p.inner.x, 20)
  metres(p.inner.y, 19.999999999999996)
  metres(p.outer.x, 23.5)
  metres(p.outer.y, 19.999999999999996)
}

///|
test "left arc lane 1 fraction 0.5" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "left",
    1,
    15.707963267948966,
  )
  metres(p.center.x, 12.904698756654492)
  metres(p.center.y, 7.095301243345507)
  metres(p.inner.x, 14.14213562373095)
  metres(p.inner.y, 5.857864376269049)
  metres(p.outer.x, 11.667261889578032)
  metres(p.outer.y, 8.332738110421966)
}

///|
test "left arc lane 1 fraction 1" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "left",
    1,
    31.41592653589793,
  )
  metres(p.center.x, 18.25)
  metres(p.center.y, 19.999999999999996)
  metres(p.inner.x, 20)
  metres(p.inner.y, 19.999999999999996)
  metres(p.outer.x, 16.5)
  metres(p.outer.y, 19.999999999999996)
}

///|
test "right arc lane -1 fraction 0.5" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "right",
    -1,
    15.707963267948966,
  )
  metres(p.center.x, 12.904698756654492)
  metres(p.center.y, -7.095301243345507)
  metres(p.inner.x, 14.14213562373095)
  metres(p.inner.y, -5.857864376269049)
  metres(p.outer.x, 11.667261889578032)
  metres(p.outer.y, -8.332738110421966)
}

///|
test "right arc lane -1 fraction 1" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "right",
    -1,
    31.41592653589793,
  )
  metres(p.center.x, 18.25)
  metres(p.center.y, -19.999999999999996)
  metres(p.inner.x, 20)
  metres(p.inner.y, -19.999999999999996)
  metres(p.outer.x, 16.5)
  metres(p.outer.y, -19.999999999999996)
}

///|
test "right arc lane 1 fraction 0.5" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "right",
    1,
    15.707963267948966,
  )
  metres(p.center.x, 15.379572490807407)
  metres(p.center.y, -4.620427509192591)
  metres(p.inner.x, 14.14213562373095)
  metres(p.inner.y, -5.857864376269049)
  metres(p.outer.x, 16.617009357883866)
  metres(p.outer.y, -3.3829906421161327)
}

///|
test "right arc lane 1 fraction 1" {
  let p = @moonroadgeom.lane_position(
    map_text(arcs_xml),
    "right",
    1,
    31.41592653589793,
  )
  metres(p.center.x, 21.75)
  metres(p.center.y, -19.999999999999996)
  metres(p.inner.x, 20)
  metres(p.inner.y, -19.999999999999996)
  metres(p.outer.x, 23.5)
  metres(p.outer.y, -19.999999999999996)
}

///|
test "before width breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 9.99)
  assert_eq(p.section_index, 0)
  metres(p.width, 2.999)
  metres(p.inner.y, 1.999)
  metres(p.outer.y, 4.998)
  metres(p.center.y, 3.4985)
}

///|
test "on width breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 10)
  assert_eq(p.section_index, 0)
  metres(p.width, 3)
  metres(p.inner.y, 2)
  metres(p.outer.y, 5)
  metres(p.center.y, 3.5)
}

///|
test "after width breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 10.01)
  assert_eq(p.section_index, 0)
  metres(p.width, 3.002)
  metres(p.inner.y, 2.0010000000000003)
  metres(p.outer.y, 5.003)
  metres(p.center.y, 3.5020000000000002)
}

///|
test "inner width affects outer lane" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 2, 10)
  assert_eq(p.section_index, 0)
  metres(p.width, 1)
  metres(p.inner.y, 5)
  metres(p.outer.y, 6)
  metres(p.center.y, 5.5)
}

///|
test "before section breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 19.99)
  assert_eq(p.section_index, 0)
  metres(p.width, 4.997999999999999)
  metres(p.inner.y, 2.9989999999999997)
  metres(p.outer.y, 7.996999999999999)
  metres(p.center.y, 5.497999999999999)
}

///|
test "on section breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 20)
  assert_eq(p.section_index, 1)
  metres(p.width, 5)
  metres(p.inner.y, 3)
  metres(p.outer.y, 8)
  metres(p.center.y, 5.5)
}

///|
test "after section breakpoint" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", -1, 20.01)
  assert_eq(p.section_index, 1)
  metres(p.width, 3)
  metres(p.inner.y, 3)
  metres(p.outer.y, 0)
  metres(p.center.y, 1.5)
}

///|
test "right lane with offset" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", -1, 9)
  assert_eq(p.section_index, 0)
  metres(p.width, 4)
  metres(p.inner.y, 1.9)
  metres(p.outer.y, -2.1)
  metres(p.center.y, -0.10000000000000009)
}

///|
test "terminal section station" {
  let p = @moonroadgeom.lane_position(map_text(sections_xml), "1", 1, 40)
  assert_eq(p.section_index, 1)
  metres(p.width, 5)
  metres(p.inner.y, 3)
  metres(p.outer.y, 8)
  metres(p.center.y, 5.5)
}

///|
test "straight right lane" {
  let p = @moonroadgeom.lane_position(map_text(straight_xml), "1", -1, 10)
  metres(p.center.x, 10)
  metres(p.center.y, -1.75)
  metres(p.outer.y, -3.5)
}

///|
test "rigid transformation of a straight lane" {
  let xml = model_xml.replace(
    old="x=\"0\" y=\"0\" hdg=\"0\"",
    new="x=\"5\" y=\"-2\" hdg=\"1.5707963267948966\"",
  )
  let p = @moonroadgeom.lane_position(map_text(xml), "a", 1, 10)
  metres(p.center.x, 3.25)
  metres(p.center.y, 8)
}

///|
test "near-zero curvature is stable" {
  let xml = model_xml.replace(old="<line/>", new="<arc curvature=\"1e-20\"/>")
  let p = @moonroadgeom.reference_position(map_text(xml), "a", 20)
  metres(p.point.x, 20)
  metres(p.point.y, 0)
}

///|
test "second reference segment owns the breakpoint" {
  let xml = model_xml.replace(
    old="length=\"20\"><line/></geometry>",
    new="length=\"10\"><line/></geometry><geometry s=\"10\" x=\"10\" y=\"0\" hdg=\"0\" length=\"10\"><arc curvature=\"0.1\"/></geometry>",
  )
  let p = @moonroadgeom.reference_position(map_text(xml), "a", 10)
  metres(p.segment_start, 10)
  metres(p.point.x, 10)
  let p = @moonroadgeom.reference_position(map_text(xml), "a", 20)
  metres(p.point.x, 18.414709848078965)
  metres(p.point.y, 4.596976941318603)
}

///|
test "zero width endpoint" {
  let xml = model_xml.replace(
    old="a=\"3.5\" b=\"0\"",
    new="a=\"1\" b=\"-0.05\"",
  )
  check_y(map_text(xml), 1, 20, 20, 0, 0, 0, 0)
}

///|
test "unknown road" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "none", 1, 0)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        { code: RoadNotFound, road_id: Some("none"), lane_id: Some(1), .. }
      )
    ),
  )
}

///|
test "center lane has no area" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", 0, 0)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure({ code: LaneNotFound, road_id: Some("a"), lane_id: Some(0), .. })
    ),
  )
}

///|
test "minimum integer lane ID" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", -2147483648, 0)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        {
          code: LaneNotFound,
          road_id: Some("a"),
          lane_id: Some(-2147483648),
          ..
        }
      )
    ),
  )
}

///|
test "negative station" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", 1, -0.01)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        { code: InvalidStation, road_id: Some("a"), lane_id: Some(1), .. }
      )
    ),
  )
}

///|
test "station past end" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", 1, 20.01)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        { code: InvalidStation, road_id: Some("a"), lane_id: Some(1), .. }
      )
    ),
  )
}

///|
test "NaN station" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", 1, 0.0 / 0.0)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        { code: InvalidStation, road_id: Some("a"), lane_id: Some(1), .. }
      )
    ),
  )
}

///|
test "infinite station" {
  let map = map_text(model_xml)
  let result = Ok(@moonroadgeom.lane_position(map, "a", 1, 1.0 / 0.0)) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure(
        { code: InvalidStation, road_id: Some("a"), lane_id: Some(1), .. }
      )
    ),
  )
}
