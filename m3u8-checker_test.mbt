///|
test "valid playlist passes" {
  let text = "#EXTM3U\n" +
    "#EXT-X-VERSION:3\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXT-X-MEDIA-SEQUENCE:0\n" +
    "#EXTINF:10.0,\n" +
    "seg0.ts\n" +
    "#EXTINF:9.5,\n" +
    "seg1.ts\n" +
    "#EXT-X-ENDLIST\n"
  let report = @m3u8-checker.check_text(text)
  assert_eq(report.segment_count, 2)
  assert_eq(report.error_count(), 0)
  assert_eq(report.warning_count(), 0)
  assert_true(report.to_json().contains("\"segment_count\":2"))
}

///|
test "missing target duration and extinf are errors" {
  let text = "#EXTM3U\nseg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.has_errors())
  assert_eq(report.error_count(), 3)
  assert_true(report.to_text().contains("missing-target-duration"))
  assert_true(report.to_text().contains("missing-extinf"))
  assert_true(report.to_text().contains("non-positive-segment-duration"))
}

///|
test "oversized segment duration is an error" {
  let text = "#EXTM3U\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXTINF:12.0,\n" +
    "seg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.has_errors())
  assert_true(report.to_text().contains("duration-exceeds-target"))
}

///|
test "duplicate uri is a warning but not an error" {
  let text = "#EXTM3U\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXTINF:1.0,\n" +
    "same.ts\n" +
    "#EXTINF:1.0,\n" +
    "same.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_eq(report.error_count(), 0)
  assert_eq(report.warning_count(), 1)
}

///|
test "byte range is parsed" {
  let text = "#EXTM3U\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXTINF:1.0,\n" +
    "#EXT-X-BYTERANGE:1024@0\n" +
    "seg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_eq(report.error_count(), 0)
  assert_eq(report.segment_count, 1)
}

///|
test "valid master playlist is classified" {
  let text = "#EXTM3U\n" +
    "#EXT-X-STREAM-INF:BANDWIDTH=1280000,RESOLUTION=1280x720\n" +
    "720p.m3u8\n" +
    "#EXT-X-STREAM-INF:BANDWIDTH=640000,RESOLUTION=854x480\n" +
    "480p.m3u8\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.to_text().contains("kind: master"))
  assert_eq(report.variant_count, 2)
  assert_eq(report.segment_count, 0)
  assert_eq(report.error_count(), 0)
}

///|
test "media tags in master playlist are errors" {
  let text = "#EXTM3U\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXT-X-STREAM-INF:BANDWIDTH=1280000\n" +
    "720p.m3u8\n" +
    "#EXTINF:10.0,\n" +
    "seg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.to_text().contains("kind: master"))
  assert_true(report.to_text().contains("target-duration-in-master"))
  assert_true(report.to_text().contains("media-segments-in-master"))
}

///|
test "invalid version and byte range offset are errors" {
  let text = "#EXTM3U\n" +
    "#EXT-X-VERSION:0\n" +
    "#EXT-X-TARGETDURATION:10\n" +
    "#EXTINF:1.0,\n" +
    "#EXT-X-BYTERANGE:1024@bad-offset\n" +
    "seg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.to_text().contains("non-positive-version"))
  assert_true(report.to_text().contains("invalid-byte-range"))
}

///|
test "csv report escapes fields" {
  let text = "#EXTM3U\nseg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  let csv = report.to_csv()
  assert_true(csv.has_prefix("severity,code,line,message"))
  assert_true(csv.contains("\"missing-extinf\""))
  assert_true(csv.contains("A segment URI must be preceded"))
}

///|
test "junit xml escapes issue messages" {
  let text = "#EXTM3U\nseg0.ts\n"
  let report = @m3u8-checker.check_text(text)
  let xml = report.to_junit_xml()
  assert_true(xml.has_prefix("<?xml version"))
  assert_true(xml.contains("<testsuite"))
  assert_true(xml.contains("missing-extinf"))
  assert_true(xml.contains("<failure"))
}

///|
test "stream info without variant uri is an error" {
  let text = "#EXTM3U\n" + "#EXT-X-STREAM-INF:BANDWIDTH=1280000\n"
  let report = @m3u8-checker.check_text(text)
  assert_true(report.to_text().contains("stream-inf-without-uri"))
}
