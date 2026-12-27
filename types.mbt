///|
/// Severity of a playlist finding.
#derive(Eq)
pub enum Severity {
  Error
  Warning
}

///|
/// HLS playlist type.
#derive(Eq, Debug)
pub enum PlaylistKind {
  Media
  Master
}

///|
/// One validation finding.
pub struct Issue {
  severity : Severity
  code : String
  message : String
  line : Int32
}

///|
/// One media segment described by an EXTINF tag and its URI.
pub struct Segment {
  duration : Double
  uri : String
  line : Int32
  byte_range : String?
}

///|
/// Parsed playlist facts. The parser intentionally keeps malformed input
/// parseable so validation can report all problems in one run.
pub struct Playlist {
  kind : PlaylistKind
  target_duration : Int32?
  media_sequence : Int32?
  version : Int32?
  segments : Array[Segment]
  variant_count : Int32
  discontinuity_count : Int32
  has_endlist : Bool
}

///|
/// Complete validation result.
pub struct Report {
  kind : PlaylistKind
  issues : Array[Issue]
  segment_count : Int32
  variant_count : Int32
  total_duration : Double
  target_duration : Int32?
}

///|
pub fn Severity::as_text(self : Severity) -> String {
  match self {
    Error => "ERROR"
    Warning => "WARNING"
  }
}

///|
pub fn PlaylistKind::as_text(self : PlaylistKind) -> String {
  match self {
    Media => "media"
    Master => "master"
  }
}

///|
pub fn Report::error_count(self : Report) -> Int32 {
  let mut count = 0
  for issue in self.issues {
    if issue.severity == Error {
      count += 1
    }
  }
  count
}

///|
pub fn Report::warning_count(self : Report) -> Int32 {
  let mut count = 0
  for issue in self.issues {
    if issue.severity == Warning {
      count += 1
    }
  }
  count
}

///|
pub fn Report::has_errors(self : Report) -> Bool {
  self.error_count() > 0
}
