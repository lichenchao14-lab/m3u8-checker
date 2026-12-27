# m3u8-checker

一个用 MoonBit 编写的静态 HLS/M3U8 播放列表检查器。它不依赖 FFmpeg，也不需要下载分片，只读取播放列表文本，自动区分媒体播放列表与 master 播放列表，检查常见的结构错误、时长异常、媒体序号、字节范围、多码率变体和重复 URI，并输出适合人工查看或 CI 消费的文本、JSON、CSV 或 JUnit XML 报告。

## 为什么做这个

在音视频转码、切片和 HLS 发布链路里，M3U8 是最常见的控制面文件之一。分片时长、`EXT-X-TARGETDURATION`、`EXT-X-MEDIA-SEQUENCE`、`EXTINF`、字节范围等字段一旦不一致，播放器可能出现卡顿、跳变、无法起播或难以定位的线上问题。

`m3u8-checker` 把这些静态检查做成一个可重复执行的命令行工具：

- 本地文件即可运行，不要求网络和媒体文件；
- 错误和警告分级，输出精确行号；
- 支持 JSON、CSV 和 JUnit XML，便于接入 CI、发布脚本、表格巡检或测试报告系统；
- 自动识别 master playlist，并检查变体 URI、`BANDWIDTH` 以及媒体标签混入等结构问题；
- 核心解析逻辑与 CLI 分离，可作为 MoonBit 库被其他工具复用。

## 已支持的检查

当前版本聚焦媒体播放列表的基础正确性：

- 首行是否为 `#EXTM3U`；
- `EXT-X-VERSION`、`EXT-X-TARGETDURATION`、`EXT-X-MEDIA-SEQUENCE` 是否为合法整数；
- `EXT-X-TARGETDURATION` 是否缺失、小于等于 0；
- `EXT-X-MEDIA-SEQUENCE` 是否为负数；
- 是否存在分片，以及分片 URI 是否为空；
- `EXTINF` 是否缺失、无法解析或时长小于等于 0；
- 分片时长是否超过目标时长（保留约 1ms 浮点容差）；
- `EXT-X-BYTERANGE` 是否符合 `length[@offset]` 的基本格式；
- 同一 URI 是否重复出现（默认警告，因为循环播放等场景可能合法）；
- master playlist 是否包含变体 URI、`EXT-X-STREAM-INF` 是否缺少 `BANDWIDTH`；
- master playlist 中是否混入 `EXT-X-TARGETDURATION`、`EXT-X-MEDIA-SEQUENCE` 或 `EXTINF` 分片；
- 统计播放列表类型、分片数量、变体数量、总时长和目标时长。

未知标签和注释会被忽略，以兼容 HLS 的前向扩展。

## 构建与测试

要求 MoonBit 工具链。

```bash
git clone https://github.com/lichenchao14-lab/m3u8-checker.git
cd m3u8-checker
moon test
moon build
```

构建产物位于：

```text
_build/native/debug/build/cmd/main/main.exe
```

## 使用方式

文本报告：

```bash
m3u8-checker examples/valid.m3u8
```

JSON 报告：

```bash
m3u8-checker --json examples/invalid.m3u8
m3u8-checker --format json examples/invalid.m3u8
```

CSV 报告：

```bash
m3u8-checker --format csv examples/invalid.m3u8
```

JUnit XML 报告：

```bash
m3u8-checker --format junit examples/invalid.m3u8
```

严格模式下，只要存在警告也返回非零退出码：

```bash
m3u8-checker --strict examples/invalid.m3u8
```

退出码约定：

- `0`：没有错误；非严格模式下允许警告；
- `1`：存在错误，或严格模式下存在警告；
- `2`：命令行参数错误。

## 输出示例

合法播放列表：

```text
M3U8 check report
kind: media
segment_count: 2
variant_count: 0
total_duration_seconds: 19.5
target_duration: 10
result: PASS
```

存在问题时：

```text
M3U8 check report
kind: media
segment_count: 3
variant_count: 0
total_duration_seconds: 14
target_duration: missing
[ERROR] missing-target-duration (line 1): EXT-X-TARGETDURATION is required for a media playlist.
[ERROR] negative-media-sequence (line 1): EXT-X-MEDIA-SEQUENCE cannot be negative.
[WARNING] duplicate-segment-uri (line 9): The same segment URI appears more than once. This can be valid for loops, but verify it is intentional.
result: FAIL (2 errors, 1 warnings)
```

JSON：

```json
{
  "kind": "media",
  "segment_count": 3,
  "variant_count": 0,
  "total_duration_seconds": 14.0,
  "target_duration": null,
  "error_count": 2,
  "warning_count": 1,
  "issues": [
    {
      "severity": "ERROR",
      "code": "missing-target-duration",
      "message": "EXT-X-TARGETDURATION is required for a media playlist.",
      "line": 1
    }
  ]
}
```

## 测试

测试覆盖：

- 合法播放列表；
- 缺少目标时长和 `EXTINF`；
- 分片时长超过目标时长；
- 重复 URI 仅作为警告；
- 字节范围解析；
- master playlist 识别、缺失变体和媒体标签混入；
- CSV/JUnit 输出转义。

```bash
moon test
```

## 范围与限制

这是一个静态 M3U8 检查器，不是完整 HLS 播放器，也不是 FFmpeg 的替代品。当前版本暂不：

- 下载或探测分片媒体内容；
- 校验加密 key、DRM、字幕、音频/视频 rendition 等复杂标签；
- 检查远程 URI 的可达性、HTTP 状态码或下载速度；
- 计算多码率选择、带宽排名和 Rendition 分组等高级策略。

这些能力可以作为后续迭代方向。

## 路线图

- [x] 支持 master playlist 与媒体 playlist 的自动识别；
- [ ] 增加 `EXT-X-KEY`、`EXT-X-MAP`、`EXT-X-MEDIA` 等标签检查；
- [ ] 支持远程 HTTP(S) 播放列表和分片可达性检查；
- [x] 增加 CSV、JUnit XML 等报告格式；
- [x] 提供 GitHub Action 示例；
- [ ] 补充真实 M3U8 样本和属性级测试矩阵。

## 许可证

MIT License。
