///|
fn usage() -> String {
  "Usage: m3u8-checker [--json] [--format text|json|csv|junit] [--strict] <playlist.m3u8>\n" +
  "       m3u8-checker --help"
}

///|
fn main {
  let args = @env.args()
  let mut format = "text"
  let mut strict = false
  let mut path : String? = None
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    i += 1
    if arg == "--json" {
      format = "json"
    } else if arg == "--format" {
      if i >= args.length() {
        eprintln("--format requires a value: text, json, or csv")
        @env.exit(2)
      }
      format = args[i]
      i += 1
    } else if arg.has_prefix("--format=") {
      let parts = arg.split("=").to_array()
      format = if parts.length() >= 2 { parts[1].to_owned() } else { "" }
    } else if arg == "--strict" {
      strict = true
    } else if arg == "-h" || arg == "--help" {
      println(usage())
      @env.exit(0)
    } else if path is None {
      path = Some(arg)
    } else {
      eprintln("Unexpected argument: \{arg}")
      eprintln(usage())
      @env.exit(2)
    }
  }

  if format != "text" &&
    format != "json" &&
    format != "csv" &&
    format != "junit" {
    eprintln("Invalid format: \{format} (expected text, json, csv, or junit)")
    @env.exit(2)
  }

  let file_path = match path {
    Some(v) => v
    None => {
      eprintln(usage())
      @env.exit(2)
    }
  }

  let text = @fs.read_text(file_path) catch {
    e => {
      eprintln("Failed to read \{file_path}: \{e}")
      @env.exit(1)
    }
  }
  let report = @m3u8_checker.check_text(text)
  if format == "json" {
    println(report.to_json())
  } else if format == "csv" {
    println(report.to_csv())
  } else if format == "junit" {
    println(report.to_junit_xml())
  } else {
    println(report.to_text())
  }

  if report.has_errors() || (strict && report.warning_count() > 0) {
    @env.exit(1)
  }
}
