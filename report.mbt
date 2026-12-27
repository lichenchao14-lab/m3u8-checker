///|
fn json_escape(value : String) -> String {
  let out = ["\""]
  for ch in value {
    match ch {
      '"' => out.push("\\\"")
      '\\' => out.push("\\\\")
      '\n' => out.push("\\n")
      '\r' => out.push("\\r")
      '\t' => out.push("\\t")
      _ => out.push(ch.to_string())
    }
  }
  out.push("\"")
  out.join("")
}

///|
fn xml_escape(value : String) -> String {
  let out = []
  for ch in value {
    match ch {
      '<' => out.push("&lt;")
      '>' => out.push("&gt;")
      '&' => out.push("&amp;")
      '"' => out.push("&quot;")
      '\'' => out.push("&apos;")
      _ => out.push(ch.to_string())
    }
  }
  out.join("")
}

///|
fn csv_escape(value : String) -> String {
  let out = ["\""]
  for ch in value {
    if ch == '"' {
      out.push("\"\"")
    } else {
      out.push(ch.to_string())
    }
  }
  out.push("\"")
  out.join("")
}

///|
fn issue_to_csv(issue : Issue) -> String {
  [
    csv_escape(issue.severity.as_text()),
    csv_escape(issue.code),
    issue.line.to_string(),
    csv_escape(issue.message),
  ].join(",")
}

///|
fn issue_to_json(issue : Issue) -> String {
  let line = issue.line.to_string()
  let severity = json_escape(issue.severity.as_text())
  let code = json_escape(issue.code)
  let message = json_escape(issue.message)
  "{\"severity\":\{severity},\"code\":\{code},\"message\":\{message},\"line\":\{line}}"
}

///|
pub fn Report::to_json(self : Report) -> String {
  let issues = self.issues.map(issue_to_json).join(",")
  let target = match self.target_duration {
    Some(v) => v.to_string()
    None => "null"
  }
  let kind = json_escape(self.kind.as_text())
  "{\"kind\":\{kind},\"segment_count\":\{self.segment_count},\"variant_count\":\{self.variant_count},\"total_duration_seconds\":\{self.total_duration},\"target_duration\":\{target},\"error_count\":\{self.error_count()},\"warning_count\":\{self.warning_count()},\"issues\":[\{issues}]}"
}

///|

///|
pub fn Report::to_csv(self : Report) -> String {
  let lines = ["severity,code,line,message"]
  for issue in self.issues {
    lines.push(issue_to_csv(issue))
  }
  lines.join("\n")
}

///|
pub fn Report::to_junit_xml(self : Report) -> String {
  let lines = [
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
    "<testsuite name=\"m3u8-checker\" tests=\"\{self.issues.length()}\" failures=\"\{self.error_count()}\" errors=\"0\" skipped=\"0\">",
  ]
  for issue in self.issues {
    let code = xml_escape(issue.code)
    let message = xml_escape(issue.message)
    let line = issue.line.to_string()
    lines.push(
      "<testcase classname=\"m3u8-checker\" name=\"\{code}\" line=\"\{line}\">",
    )
    if issue.severity == Error {
      lines.push("<failure message=\"\{message}\">\{message}</failure>")
    } else {
      lines.push("<system-out message=\"\{message}\">\{message}</system-out>")
    }
    lines.push("</testcase>")
  }
  lines.push("</testsuite>")
  lines.join("\n")
}

///|
pub fn Report::to_text(self : Report) -> String {
  let lines = [
    "M3U8 check report",
    "kind: \{self.kind.as_text()}",
    "segment_count: \{self.segment_count}",
    "variant_count: \{self.variant_count}",
    "total_duration_seconds: \{self.total_duration}",
  ]
  match self.target_duration {
    Some(v) => lines.push("target_duration: \{v}")
    None => lines.push("target_duration: missing")
  }

  if self.issues.length() == 0 {
    lines.push("result: PASS")
  } else {
    for issue in self.issues {
      lines.push(
        "[\{issue.severity.as_text()}] \{issue.code} (line \{issue.line}): \{issue.message}",
      )
    }
    lines.push(
      "result: FAIL (\{self.error_count()} errors, \{self.warning_count()} warnings)",
    )
  }
  lines.join("\n")
}
