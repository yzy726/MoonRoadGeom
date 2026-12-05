///|
let usage : String =
  #|Usage:
  #|  moonroadgeom inspect FILE
  #|  moonroadgeom query FILE ROAD_ID LANE_ID S
  #|  moonroadgeom export FILE svg|json [MAX_STEP [MAX_SAMPLES]]
  #|
  #|Coordinates and stations are in metres. Export defaults to 1 metre
  #|maximum station spacing and a budget of 200000 lane positions.

///|
suberror CliError {
  Usage(String)
  Input(String)
}

///|
fn load_map(file : String) -> @road.RoadMap raise {
  let limits = @road.Limits::new()
  match read_file(file[:], max_bytes=limits.max_bytes) {
    Ok(bytes) => @road.parse_map(bytes, limits~)
    Err(TooLarge) =>
      raise Input("LimitExceeded: input exceeds the XML byte limit")
    Err(IoFailure) | Err(InvalidLimit) =>
      raise Input("InputError: cannot read \{file}")
  }
}

///|
fn double_argument(text : String, name : String) -> Double raise CliError {
  @string.parse_double(text[:]) catch {
    _ => raise Usage("invalid \{name}")
  }
}

///|
fn int_argument(text : String, name : String) -> Int32 raise CliError {
  @string.parse_int(text[:]) catch {
    _ => raise Usage("invalid \{name}")
  }
}

///|
fn inspect_map(map : @road.RoadMap) -> Json {
  let roads = map
    .road_ids()
    .map(fn(id) -> Json {
      let length = map.road_length(id).unwrap_or(0.0)
      { "id": ToJson::to_json(id), "length": Json::number(length) }
    })
  {
    "schema_version": 1,
    "mode": "planar",
    "opendrive": ToJson::to_json("1.\{map.revision_minor()}"),
    "roads": Json::array(roads),
  }
}

///|
fn print_export(
  file : String,
  format : String,
  step : Double,
  samples : Int32,
) -> Unit raise {
  if format != "svg" && format != "json" {
    raise Usage("export format must be svg or json")
  }
  let map = load_map(file)
  let limits = @road.Limits::new(max_samples=samples)
  let output = if format == "svg" {
    @road.export_svg(map, max_step=step, limits~)
  } else {
    @road.export_json(map, max_step=step, limits~).stringify()
  }
  println(output)
}

///|
fn run(args : ArrayView[String]) -> Unit raise {
  match args {
    ["--help"] | ["-h"] => println(usage)
    ["--version"] => println("moonroadgeom 0.2.0")
    ["inspect", file] => println(inspect_map(load_map(file)).stringify())
    ["query", file, road_id, lane, station] => {
      let lane_id = int_argument(lane, "lane ID")
      let s = double_argument(station, "station")
      let position = @road.lane_position(load_map(file), road_id, lane_id, s)
      println(position.to_json().stringify())
    }
    ["export", file, format, .. rest] => {
      let default_samples = @road.Limits::new().max_samples
      let (step, samples) = match rest {
        [] => (1.0, default_samples)
        [step] => (double_argument(step, "maximum step"), default_samples)
        [step, samples] =>
          (
            double_argument(step, "maximum step"),
            int_argument(samples, "sample budget"),
          )
        _ => raise Usage("too many export arguments")
      }
      print_export(file, format, step, samples)
    }
    _ => raise Usage("unknown command or wrong number of arguments")
  }
}

///|
fn render_error(d : @road.Diagnostic) -> String {
  let out = StringBuilder()
  out.write_string("\{@debug.to_string(d.code)}: \{d.message}")
  if d.line is Some(line) && d.column is Some(column) {
    out.write_string(" at XML \{line}:\{column}")
  }
  if d.road_id is Some(id) {
    out.write_string(" road=\{ToJson::to_json(id).stringify()}")
  }
  if d.lane_id is Some(id) {
    out.write_string(" lane=\{id}")
  }
  if d.s is Some(station) {
    out.write_string(" s=\{station}")
  }
  out.to_string()
}

///|
fn main {
  run(@env.args()[1:]) catch {
    Usage(message) => {
      stderr(message[:])
      stderr(usage[:])
      exit_cli(2)
    }
    Input(message) => {
      stderr(message[:])
      exit_cli(1)
    }
    @road.Failure(d) => {
      stderr(render_error(d)[:])
      exit_cli(1)
    }
    error => {
      stderr(@debug.to_string(error)[:])
      exit_cli(1)
    }
  }
}
