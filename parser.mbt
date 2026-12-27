///|
fn value_after_colon(line : String) -> String {
  let parts = line.split(":").to_array()
  if parts.length() >= 2 {
    parts[1].trim().to_owned()
  } else {
    ""
  }
}

///|
fn parse_int_value(value : StringView) -> Int32? {
  Some(@string.parse_int(value)) catch {
    _ => None
  }
}

///|
fn parse_double_value(value : StringView) -> Double? {
  Some(@string.parse_double(value)) catch {
    _ => None
  }
}

///|
fn first_comma_part(value : String) -> String {
  let parts = value.split(",").to_array()
  if parts.length() > 0 {
    parts[0].trim().to_owned()
  } else {
    ""
  }
}

///|
fn add_issue(
  issues : Array[Issue],
  severity : Severity,
  code : String,
  message : String,
  line : Int32,
) -> Unit {
  issues.push(Issue::{ severity, code, message, line, })
}

///|
/// Parse an M3U8 playlist without throwing on malformed tags.
/// Structural and semantic problems are accumulated in `issues`.
pub fn parse_playlist(text : String, issues : Array[Issue]) -> Playlist {
  let mut target_duration : Int32? = None
  let mut media_sequence : Int32? = None
  let mut version : Int32? = None
  let segments : Array[Segment] = []
  let mut variant_count = 0
  let mut stream_inf_count = 0
  let mut discontinuity_count = 0
  let mut has_endlist = false
  let mut pending_duration : Double? = None
  let mut pending_byte_range : String? = None
  let mut pending_variant = false
  let mut header_checked = false

  let lines = text.split("\n").to_array()
  let mut i = 0
  while i < lines.length() {
    let line_number = i + 1
    let line : String = lines[i].trim().to_owned()
    i += 1

    if line == "" {
      continue
    }

    if !header_checked {
      header_checked = true
      if line != "#EXTM3U" {
        add_issue(
          issues,
          Error,
          "missing-extm3u",
          "The first non-empty line must be #EXTM3U.",
          line_number,
        )
      }
    }

    if line.has_prefix("#EXT-X-VERSION:") {
      let value = value_after_colon(line)
      match parse_int_value(value) {
        Some(v) => version = Some(v)
        None =>
          add_issue(
            issues,
            Error,
            "invalid-version",
            "EXT-X-VERSION must contain an integer.",
            line_number,
          )
      }
    } else if line.has_prefix("#EXT-X-TARGETDURATION:") {
      let value = value_after_colon(line)
      match parse_int_value(value) {
        Some(v) => target_duration = Some(v)
        None =>
          add_issue(
            issues,
            Error,
            "invalid-target-duration",
            "EXT-X-TARGETDURATION must contain an integer number of seconds.",
            line_number,
          )
      }
    } else if line.has_prefix("#EXT-X-MEDIA-SEQUENCE:") {
      let value = value_after_colon(line)
      match parse_int_value(value) {
        Some(v) => media_sequence = Some(v)
        None =>
          add_issue(
            issues,
            Error,
            "invalid-media-sequence",
            "EXT-X-MEDIA-SEQUENCE must contain a non-negative integer.",
            line_number,
          )
      }
    } else if line.has_prefix("#EXT-X-STREAM-INF:") {
      stream_inf_count += 1
      pending_variant = true
      let attributes = value_after_colon(line)
      if !attributes.contains("BANDWIDTH=") {
        add_issue(
          issues,
          Error,
          "missing-stream-bandwidth",
          "EXT-X-STREAM-INF must include a BANDWIDTH attribute.",
          line_number,
        )
      }
    } else if line.has_prefix("#EXT-X-DISCONTINUITY") {
      discontinuity_count += 1
    } else if line.has_prefix("#EXT-X-BYTERANGE:") {
      let value = value_after_colon(line)
      if value == "" {
        add_issue(
          issues,
          Error,
          "empty-byte-range",
          "EXT-X-BYTERANGE requires a range value.",
          line_number,
        )
      } else {
        pending_byte_range = Some(value)
      }
    } else if line.has_prefix("#EXTINF:") {
      let value = value_after_colon(line)
      let duration_text = first_comma_part(value)
      match parse_double_value(duration_text) {
        Some(duration) => {
          if duration <= 0.0 {
            add_issue(
              issues,
              Error,
              "non-positive-duration",
              "EXTINF duration must be greater than zero.",
              line_number,
            )
          }
          pending_duration = Some(duration)
        }
        None =>
          add_issue(
            issues,
            Error,
            "invalid-extinf-duration",
            "EXTINF duration could not be parsed as a number.",
            line_number,
          )
      }
    } else if line.has_prefix("#EXT-X-ENDLIST") {
      has_endlist = true
    } else if line.has_prefix("#") {
      // Unknown tags and comments are intentionally ignored. HLS players
      // should tolerate forward-compatible tags.
    } else if pending_variant {
      variant_count += 1
      pending_variant = false
    } else {
      if pending_duration is None {
        add_issue(
          issues,
          Error,
          "missing-extinf",
          "A segment URI must be preceded by an EXTINF tag.",
          line_number,
        )
      }
      let duration = match pending_duration {
        Some(v) => v
        None => 0.0
      }
      segments.push(Segment::{
        duration,
        uri: line,
        line: line_number,
        byte_range: pending_byte_range,
      })
      pending_duration = None
      pending_byte_range = None
    }
  }

  if pending_duration is Some(_) {
    add_issue(
      issues,
      Error,
      "extinf-without-uri",
      "The final EXTINF tag is not followed by a segment URI.",
      lines.length(),
    )
  }

  if pending_variant {
    add_issue(
      issues,
      Error,
      "stream-inf-without-uri",
      "The final EXT-X-STREAM-INF tag is not followed by a variant URI.",
      lines.length(),
    )
  }

  let kind = if stream_inf_count > 0 { Master } else { Media }

  Playlist::{
    kind,
    target_duration,
    media_sequence,
    version,
    segments,
    variant_count,
    discontinuity_count,
    has_endlist,
  }
}

///|
/// Validate a parsed playlist and append semantic findings.
pub fn validate_playlist(playlist : Playlist, issues : Array[Issue]) -> Double {
  if playlist.kind == Master {
    if playlist.variant_count == 0 {
      add_issue(
        issues,
        Error,
        "empty-master-playlist",
        "The master playlist does not contain any variant URIs.",
        1,
      )
    }
    if playlist.target_duration is Some(_) {
      add_issue(
        issues,
        Error,
        "target-duration-in-master",
        "EXT-X-TARGETDURATION is only valid in a media playlist.",
        1,
      )
    }
    if playlist.media_sequence is Some(_) {
      add_issue(
        issues,
        Error,
        "media-sequence-in-master",
        "EXT-X-MEDIA-SEQUENCE is only valid in a media playlist.",
        1,
      )
    }
    if playlist.segments.length() > 0 {
      add_issue(
        issues,
        Error,
        "media-segments-in-master",
        "A master playlist must not contain EXTINF segment URIs.",
        playlist.segments[0].line,
      )
    }
    return 0.0
  }

  match playlist.target_duration {
    None =>
      add_issue(
        issues,
        Error,
        "missing-target-duration",
        "EXT-X-TARGETDURATION is required for a media playlist.",
        1,
      )
    Some(v) if v <= 0 =>
      add_issue(
        issues,
        Error,
        "non-positive-target-duration",
        "EXT-X-TARGETDURATION must be greater than zero.",
        1,
      )
    _ => ()
  }

  match playlist.version {
    Some(v) if v <= 0 =>
      add_issue(
        issues,
        Error,
        "non-positive-version",
        "EXT-X-VERSION must be a positive integer.",
        1,
      )
    _ => ()
  }

  match playlist.media_sequence {
    Some(v) if v < 0 =>
      add_issue(
        issues,
        Error,
        "negative-media-sequence",
        "EXT-X-MEDIA-SEQUENCE cannot be negative.",
        1,
      )
    _ => ()
  }

  if playlist.segments.length() == 0 {
    add_issue(
      issues,
      Error,
      "empty-playlist",
      "The playlist does not contain any segment URIs.",
      1,
    )
  }

  let mut total_duration = 0.0
  let target = playlist.target_duration.unwrap_or(0)
  let mut i = 0
  while i < playlist.segments.length() {
    let segment = playlist.segments[i]
    total_duration += segment.duration

    if segment.uri == "" {
      add_issue(
        issues,
        Error,
        "empty-segment-uri",
        "A segment URI must not be empty.",
        segment.line,
      )
    }

    if segment.duration <= 0.0 {
      add_issue(
        issues,
        Error,
        "non-positive-segment-duration",
        "Segment duration must be greater than zero.",
        segment.line,
      )
    } else if target > 0 && segment.duration > target.to_double() + 0.001 {
      add_issue(
        issues,
        Error,
        "duration-exceeds-target",
        "Segment duration exceeds EXT-X-TARGETDURATION by more than tolerance.",
        segment.line,
      )
    }

    match segment.byte_range {
      Some(range) => {
        let parts = range.split("@").to_array()
        let length_valid = parts.length() >= 1 &&
          parse_int_value(parts[0]) is Some(_)
        let offset_valid = if parts.length() == 2 {
          parse_int_value(parts[1]) is Some(_)
        } else {
          true
        }
        if !length_valid || !offset_valid {
          add_issue(
            issues,
            Error,
            "invalid-byte-range",
            "EXT-X-BYTERANGE must use length[@offset] syntax with integer values.",
            segment.line,
          )
        }
      }
      None => ()
    }

    let mut j = 0
    while j < i {
      if playlist.segments[j].uri == segment.uri {
        add_issue(
          issues,
          Warning,
          "duplicate-segment-uri",
          "The same segment URI appears more than once. This can be valid for loops, but verify it is intentional.",
          segment.line,
        )
        break
      }
      j += 1
    }

    i += 1
  }

  total_duration
}

///|
/// Parse and validate M3U8 text in one call.
pub fn check_text(text : String) -> Report {
  let issues : Array[Issue] = []
  let playlist = parse_playlist(text, issues)
  let total_duration = validate_playlist(playlist, issues)
  Report::{
    kind: playlist.kind,
    issues,
    segment_count: playlist.segments.length(),
    variant_count: playlist.variant_count,
    total_duration,
    target_duration: playlist.target_duration,
  }
}
