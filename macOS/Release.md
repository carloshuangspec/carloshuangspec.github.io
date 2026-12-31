**Framepick 1.3 for Mac · macOS 13+ · Apple Silicon + Intel · MIT**

[下载安装与权限指南](https://github.com/carloshuangspec/carloshuangspec.github.io/blob/v1.3.0/macOS/INSTALL.zh-CN.md) · [Apple 官方首次打开说明](https://support.apple.com/zh-cn/102445) · [Source](https://github.com/carloshuangspec/carloshuangspec.github.io/tree/v1.3.0/macOS)

Download **Framepick-macOS.dmg**, drag the app into Applications and open it there. The ZIP contains the same app. This build is ad hoc signed and has no Apple Developer ID or notarization. macOS can block the first launch. [Apple's explanation](https://support.apple.com/en-us/102445).

**Public beta** · Album writes and Lightroom Classic plug-in integration are experimental.

### First pass after a shoot

- Start with the focus review queue. When a comparison is available, look at the suspect on the right and a reference on the left. **X** marks a reject, **U** clears the flag, **Z** undoes a decision. Nothing is deleted.
- Sort keepers with **1 / 2 / 3**. Name the buckets and confirm additions to Apple Photos. Folder imports can copy originals into Photos, including metadata. If iCloud Photos is on, Apple may sync them. Review the count before confirming.
- Import nested folders, group bursts by time and pair matching RAW/JPEG files. Set ratings with **Option + 1–5**, export with **⌘E**. Lightroom Classic mode includes copies, merged XMP sidecars, a local ratings manifest and a Lua plug-in.
- Internal QA used synthetic fixtures. Live Photos permissions, album updates and Lightroom catalog writes require a user-approved run on your Mac.

公测版。相簿写入与 Lightroom 插件为实验功能。先用 X / U 复核疑似糊片，再用 1 / 2 / 3 分入自定义类别，确认后向苹果照片相簿追加。按 ⌥ + 1–5 设星，⌘E 交给 Lightroom Classic。独立下载，无需注册或 API Key。
