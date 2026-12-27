///|
fn usage() -> String {
  "Usage: m3u8-checker [--json] [--strict] <playlist.m3u8>\n" +
  "       m3u8-checker --help"
}

///|
async fn main {
  let args = @env.args()
  let mut as_json = false
  let mut strict = false
  let mut path : String? = None
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    i += 1
    match arg {
      "--json" => as_json = true
      "--strict" => strict = true
      "-h" | "--help" => {
        println(usage())
        @env.exit(0)
      }
      _ if path is None => path = Some(arg)
      _ => {
        eprintln("Unexpected argument: \{arg}")
        eprintln(usage())
        @env.exit(2)
      }
    }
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
  if as_json {
    println(report.to_json())
  } else {
    println(report.to_text())
  }

  if report.has_errors() || (strict && report.warning_count() > 0) {
    @env.exit(1)
  }
}
