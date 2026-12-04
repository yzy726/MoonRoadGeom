///|
let model_xml : String = "<OpenDRIVE><header revMajor=\"1\" revMinor=\"8\"/><road id=\"a\" length=\"20\" junction=\"-1\"><planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"20\"><line/></geometry></planView><lanes><laneSection s=\"0\"><left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left><center><lane id=\"0\" type=\"none\"/></center></laneSection></lanes></road></OpenDRIVE>"

///|
fn model_error(
  source : String,
  expected : @moonroadgeom.ErrorCode,
) -> Unit raise {
  let result = Ok(@moonroadgeom.parse_map(@utf8.encode(source[:]))) catch {
    e => Err(e)
  }
  match result {
    Err(Failure(diagnostic)) => {
      assert_true(diagnostic.code == expected)
      assert_true(diagnostic.line.unwrap_or(0) > 0)
    }
    _ => fail("expected a source-located error")
  }
}

///|
test "parse indexes road and version" {
  let map = @moonroadgeom.parse_map(@utf8.encode(model_xml[:]))
  assert_eq(map.road_ids(), ["a"])
  assert_eq(map.revision_minor(), 8)
}

///|
test "truncated XML" {
  model_error(model_xml.replace(old="</OpenDRIVE>", new=""), XmlSyntax)
}

///|
test "mismatched XML" {
  model_error(model_xml.replace(old="</road>", new="</lane>"), XmlSyntax)
}

///|
test "unsupported version" {
  model_error(
    model_xml.replace(old="revMinor=\"8\"", new="revMinor=\"9\""),
    UnsupportedVersion,
  )
}

///|
test "missing version" {
  model_error(model_xml.replace(old=" revMinor=\"8\"", new=""), MissingField)
}

///|
test "missing road ID" {
  model_error(model_xml.replace(old=" id=\"a\"", new=""), MissingField)
}

///|
test "empty road ID" {
  model_error(model_xml.replace(old="id=\"a\"", new="id=\"\""), InvalidValue)
}

///|
test "bad length" {
  model_error(
    model_xml.replace(old="length=\"20\"", new="length=\"no\""),
    InvalidValue,
  )
}

///|
test "negative length" {
  model_error(
    model_xml.replace(old="length=\"20\"", new="length=\"-20\""),
    InvalidValue,
  )
}

///|
test "infinite x" {
  model_error(model_xml.replace(old="x=\"0\"", new="x=\"1e400\""), InvalidValue)
}

///|
test "unsupported spiral" {
  model_error(
    model_xml.replace(old="<line/>", new="<spiral/>"),
    UnsupportedFeature,
  )
}

///|
test "unsupported border" {
  model_error(
    model_xml.replace(old="<width", new="<border"),
    UnsupportedFeature,
  )
}

///|
test "single-side section" {
  model_error(
    model_xml.replace(
      old="<laneSection",
      new="<laneSection singleSide=\"true\"",
    ),
    UnsupportedFeature,
  )
}

///|
test "junction reference" {
  model_error(
    model_xml.replace(old="junction=\"-1\"", new="junction=\"3\""),
    UnsupportedFeature,
  )
}

///|
test "junction element" {
  model_error(
    model_xml.replace(
      old="</OpenDRIVE>",
      new="<junction id=\"1\"/></OpenDRIVE>",
    ),
    UnsupportedFeature,
  )
}

///|
test "negative width" {
  model_error(model_xml.replace(old="a=\"3.5\"", new="a=\"-1\""), InvalidValue)
}

///|
test "negative interior width" {
  model_error(
    model_xml.replace(
      old="a=\"3.5\" b=\"0\" c=\"0\"",
      new="a=\"3.5\" b=\"-4\" c=\"1\"",
    ),
    InvalidValue,
  )
}

///|
test "missing initial width" {
  model_error(
    model_xml.replace(old="sOffset=\"0\"", new="sOffset=\"2\""),
    InvalidLayout,
  )
}

///|
test "wrong lane side" {
  model_error(model_xml.replace(old="id=\"1\"", new="id=\"-1\""), InvalidLayout)
}

///|
test "missing inner lane" {
  model_error(model_xml.replace(old="id=\"1\"", new="id=\"2\""), InvalidLayout)
}

///|
test "missing center" {
  model_error(
    model_xml.replace(
      old="<center><lane id=\"0\" type=\"none\"/></center>",
      new="",
    ),
    MissingField,
  )
}

///|
test "invalid center" {
  model_error(model_xml.replace(old="id=\"0\"", new="id=\"1\""), InvalidLayout)
}

///|
test "geometry gap" {
  model_error(
    model_xml.replace(old="geometry s=\"0\"", new="geometry s=\"1\""),
    InvalidLayout,
  )
}

///|
test "geometry shortfall" {
  model_error(
    model_xml.replace(old="length=\"20\"><line", new="length=\"19\"><line"),
    InvalidLayout,
  )
}

///|
test "missing initial section" {
  model_error(
    model_xml.replace(old="laneSection s=\"0\"", new="laneSection s=\"1\""),
    InvalidLayout,
  )
}

///|
test "offset outside road" {
  model_error(
    model_xml.replace(
      old="<lanes>",
      new="<lanes><laneOffset s=\"20\" a=\"0\" b=\"0\" c=\"0\" d=\"0\"/>",
    ),
    InvalidLayout,
  )
}

///|
test "external entity" {
  model_error(
    model_xml.replace(
      old="<OpenDRIVE>",
      new="<!DOCTYPE OpenDRIVE SYSTEM \"file:///never-read\"><OpenDRIVE>",
    ),
    UnsupportedFeature,
  )
}

///|
test "non-UTF8 declaration" {
  model_error(
    model_xml.replace(
      old="<OpenDRIVE>",
      new="<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><OpenDRIVE>",
    ),
    UnsupportedFeature,
  )
}

///|
test "namespaced OpenDRIVE" {
  model_error(
    model_xml.replace(old="<OpenDRIVE>", new="<OpenDRIVE xmlns=\"urn:other\">"),
    UnsupportedFeature,
  )
}

///|
test "nonempty road link" {
  model_error(
    model_xml.replace(
      old="<planView>",
      new="<link><successor elementType=\"road\" elementId=\"2\"/></link><planView>",
    ),
    UnsupportedFeature,
  )
}

///|
test "overlapping segments" {
  model_error(
    model_xml.replace(
      old="</geometry>",
      new="</geometry><geometry s=\"19\" x=\"19\" y=\"0\" hdg=\"0\" length=\"1\"><line/></geometry>",
    ),
    InvalidLayout,
  )
}

///|
test "duplicate road" {
  model_error(
    model_xml.replace(
      old="</OpenDRIVE>",
      new="<road id=\"a\" length=\"20\" junction=\"-1\"><planView><geometry s=\"0\" x=\"0\" y=\"0\" hdg=\"0\" length=\"20\"><line/></geometry></planView><lanes><laneSection s=\"0\"><left><lane id=\"1\" type=\"driving\"><width sOffset=\"0\" a=\"3.5\" b=\"0\" c=\"0\" d=\"0\"/></lane></left><center><lane id=\"0\" type=\"none\"/></center></laneSection></lanes></road></OpenDRIVE>",
    ),
    InvalidLayout,
  )
}

///|
test "input byte limit" {
  let input = @utf8.encode(model_xml[:])
  let result = Ok(
    @moonroadgeom.parse_map(
      input,
      limits=@moonroadgeom.Limits::new(max_bytes=8),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(Failure({ code: LimitExceeded, .. })))
}

///|
test "node limit" {
  let result = Ok(
    @moonroadgeom.parse_map(
      @utf8.encode(model_xml[:]),
      limits=@moonroadgeom.Limits::new(max_nodes=3),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(Failure({ code: LimitExceeded, .. })))
}

///|
test "depth limit" {
  let result = Ok(
    @moonroadgeom.parse_map(
      @utf8.encode(model_xml[:]),
      limits=@moonroadgeom.Limits::new(max_depth=3),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(Failure({ code: LimitExceeded, .. })))
}

///|
test "attribute length limit" {
  let result = Ok(
    @moonroadgeom.parse_map(
      @utf8.encode(model_xml[:]),
      limits=@moonroadgeom.Limits::new(max_string=3),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(result is Err(Failure({ code: LimitExceeded, .. })))
}

///|
test "malformed UTF-8" {
  let result = Ok(@moonroadgeom.parse_map(b"\xFF")) catch { e => Err(e) }
  assert_true(result is Err(Failure({ code: XmlSyntax, .. })))
}

///|
test "no unexpected character content in a geometry element" {
  let source = model_xml.replace(
    old="<line/>",
    new="<line>invalid geometry</line>",
  )
  model_error(source, XmlSyntax)
}

///|
test "DOCTYPE text inside a comment is harmless" {
  let source = "<!-- <!DOCTYPE example> -->" + model_xml
  assert_eq(@moonroadgeom.parse_map(@utf8.encode(source[:])).road_ids(), ["a"])
}

///|
test "DOCTYPE text inside processing instructions is harmless" {
  let source = "<?example <!DOCTYPE example>?>" + model_xml
  assert_eq(@moonroadgeom.parse_map(@utf8.encode(source[:])).road_ids(), ["a"])
}

///|
test "DOCTYPE is rejected after a harmless comment at its source line" {
  let source = "<!-- metadata -->\n<!DOCTYPE OpenDRIVE SYSTEM \"file:///never-read\">\n" +
    model_xml
  let result = Ok(@moonroadgeom.parse_map(@utf8.encode(source[:]))) catch {
    e => Err(e)
  }
  assert_true(
    result
    is Err(
      Failure({ code: UnsupportedFeature, line: Some(2), column: Some(1), .. })
    ),
  )
}
