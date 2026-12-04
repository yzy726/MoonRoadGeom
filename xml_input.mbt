///|
priv struct XmlNode {
  element : @xml.XmlElement
  position : @xml.SourcePosition
  children : Array[XmlNode]
  mut text_at : @xml.SourcePosition?
}

///|
fn XmlNode::problem(
  self : XmlNode,
  code : ErrorCode,
  message : String,
) -> RoadError {
  diagnostic(
    code,
    message,
    line=self.position.line,
    column=self.position.column,
  )
}

///|
// Inspect markup before constructing the XML reader, which can process the
// DTD internally before emitting an event. Skip opaque XML content.
fn reject_doctype(source : String) -> Unit raise RoadError {
  if !source.contains("<!DOCTYPE") {
    return
  }
  let mut cursor = 0
  while source[cursor:].find("<") is Some(offset) {
    let start = cursor + offset
    let markup = source[start:]
    if markup.has_prefix("<!DOCTYPE") {
      let mut line = 1
      let mut column = 1
      let mut after_cr = false
      for ch in source[:start] {
        if ch == '\r' || ch == '\n' {
          if ch == '\r' || !after_cr {
            line += 1
          }
          column = 1
        } else {
          column += 1
        }
        after_cr = ch == '\r'
      }
      raise diagnostic(
        UnsupportedFeature,
        "DOCTYPE is disabled",
        line~,
        column~,
      )
    }
    let (opener, closer) = if markup.has_prefix("<!--") {
      (4, "-->")
    } else if markup.has_prefix("<![CDATA[") {
      (9, "]]>")
    } else if markup.has_prefix("<?") {
      (2, "?>")
    } else {
      cursor = start + 1
      continue
    }
    let content = start + opener
    match source[content:].find(closer) {
      Some(end) => cursor = content + end + closer.length()
      None => return // The XML reader reports an unterminated opaque section.
    }
  }
}

///|
fn xml_document(data : Bytes, limits : Limits) -> XmlNode raise RoadError {
  if limits.max_bytes <= 0 ||
    limits.max_nodes <= 0 ||
    limits.max_depth <= 0 ||
    limits.max_string <= 0 ||
    limits.max_roads <= 0 {
    raise diagnostic(InvalidValue, "XML limits must be positive")
  }
  if data.length() > limits.max_bytes {
    raise diagnostic(LimitExceeded, "XML byte limit exceeded")
  }
  let source = @utf8.decode(data[:]) catch {
    _ => raise diagnostic(XmlSyntax, "input is not valid UTF-8")
  }
  reject_doctype(source)
  let reader = @xml.Reader::from_string(source)
  let stack : Array[XmlNode] = []
  let mut root = None
  let mut nodes = 0
  while true {
    let event = reader.read_event() catch {
      At(error~, span~) =>
        raise diagnostic(
          XmlSyntax,
          error.to_string(),
          line=span.start.line,
          column=span.start.column,
        )
    }
    let position = event.span.start
    match event.kind {
      Start(element) | Empty(element) => {
        let node = { element, position, children: [], text_at: None, }
        nodes += 1
        if nodes > limits.max_nodes || stack.length() >= limits.max_depth {
          raise node.problem(LimitExceeded, "XML node or depth limit exceeded")
        }
        if element.name.length() > limits.max_string {
          raise node.problem(
            LimitExceeded,
            "XML element name exceeds string limit",
          )
        }
        for attr in element.attributes {
          if attr.name.length() > limits.max_string ||
            attr.value.length() > limits.max_string {
            raise node.problem(
              LimitExceeded,
              "XML attribute exceeds string limit",
            )
          }
        }
        if stack.is_empty() {
          root = Some(node)
        } else {
          stack[stack.length() - 1].children.push(node)
        }
        if event.kind is Start(_) {
          stack.push(node)
        }
      }
      End(_) => ignore(stack.pop())
      Decl(version~, encoding~, ..) =>
        if version != "1.0" ||
          (encoding is Some(value) && value.to_upper() != "UTF-8") {
          raise diagnostic(
            UnsupportedFeature,
            "only XML 1.0 encoded as UTF-8 is supported",
            line=position.line,
            column=position.column,
          )
        }
      Text(text) | CData(text) | Comment(text) | PI(data=text, ..) => {
        if text.length() > limits.max_string {
          raise diagnostic(
            LimitExceeded,
            "XML content exceeds string limit",
            line=position.line,
            column=position.column,
          )
        }
        if (event.kind is Text(_) || event.kind is CData(_)) &&
          text.trim(chars=" \t\r\n").length() != 0 &&
          !stack.is_empty() {
          let current = stack[stack.length() - 1]
          if current.text_at is None {
            current.text_at = Some(position)
          }
        }
      }
      DocType(_) =>
        raise diagnostic(
          UnsupportedFeature,
          "DOCTYPE is disabled",
          line=position.line,
          column=position.column,
        )
      Eof => break
    }
  }
  match root {
    Some(node) if stack.is_empty() => node
    _ =>
      raise diagnostic(
        XmlSyntax,
        "expected a complete XML document",
        line=reader.line(),
        column=reader.column(),
      )
  }
}

///|
fn XmlNode::members(self : XmlNode, tag : String) -> Array[XmlNode] {
  self.children.filter(fn(node) { node.element.name == tag })
}

///|
fn XmlNode::one(self : XmlNode, tag : String) -> XmlNode raise RoadError {
  match self.members(tag) {
    [node] => node
    [] =>
      raise self.problem(
        MissingField,
        "missing <\{tag}> in <\{self.element.name}>",
      )
    _ =>
      raise self.problem(
        InvalidLayout,
        "duplicate <\{tag}> in <\{self.element.name}>",
      )
  }
}

///|
fn XmlNode::require(self : XmlNode, name : String) -> String raise RoadError {
  match self.element.get(name) {
    Some(v) => v
    None =>
      raise self.problem(
        MissingField,
        "missing attribute \{name} on <\{self.element.name}>",
      )
  }
}

///|
fn XmlNode::number(self : XmlNode, name : String) -> Double raise RoadError {
  let value = self.require(name)
  let number = @string.parse_double(value.trim()) catch {
    _ => raise self.problem(InvalidValue, "invalid number in attribute \{name}")
  }
  guard finite(number) else {
    raise self.problem(InvalidValue, "non-finite number in attribute \{name}")
  }
  number
}

///|
fn XmlNode::integer(self : XmlNode, name : String) -> Int32 raise RoadError {
  let value = self.require(name)
  @string.parse_int(value.trim()) catch {
    _ =>
      raise self.problem(InvalidValue, "invalid integer in attribute \{name}")
  }
}

///|
fn XmlNode::allow(self : XmlNode, tags : Array[String]) -> Unit raise RoadError {
  if self.text_at is Some(position) {
    raise diagnostic(
      XmlSyntax,
      "unexpected text in <\{self.element.name}>",
      line=position.line,
      column=position.column,
    )
  }
  if self.element.get("xmlns") is Some(ns) && ns != "" {
    raise self.problem(
      UnsupportedFeature,
      "OpenDRIVE elements must be unqualified",
    )
  }
  for node in self.children {
    if !tags.contains(node.element.name) {
      raise node.problem(
        UnsupportedFeature,
        "unsupported <\{node.element.name}> in <\{self.element.name}>",
      )
    }
  }
}

///|
fn XmlNode::empty(self : XmlNode) -> Unit raise RoadError {
  self.allow([])
}
