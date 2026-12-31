# Framepick for Mac 安装与第一轮选片

适用 macOS 13 或更高版本，Apple Silicon 和 Intel 通用。[源码与 MIT 许可](../LICENSE) · [最新版本](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/latest)

## 下载和首次打开

1. [下载 Framepick-macOS.dmg](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/latest/download/Framepick-macOS.dmg)。ZIP 是同一个应用的另一种打包方式。无需同时下载，也无需安装编译工具。
2. 可在终端运行下方命令，将输出与同一版本的 [SHA256SUMS.txt](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/latest/download/SHA256SUMS.txt) 中 DMG 那一行逐字比较。不一致时停止安装。校验值可检测下载损坏，无法替代开发者身份证书。
3. 双击 DMG，将 Framepick 拖到 Applications（应用程序），弹出磁盘映像。使用 ZIP 则解压，把 Framepick.app 移到应用程序。首次请从应用程序打开。
4. 本版本使用 ad hoc 签名，未用 Apple Developer ID 签名，未经 Apple 公证。如果系统仅提示无法验证开发者，请先关闭提示。在你确认软件来源、版本和完整性后，打开 **系统设置 → 隐私与安全性 → 安全性**，找到刚才拦截的 Framepick，按 **仍要打开**，依系统提示验证后点 **打开**。仅对本应用操作。组织管理的 Mac 可能需要管理员批准。
5. 若系统报告恶意软件、损坏或文件已被篡改，停止安装并核对来源。无需关闭 Gatekeeper 或运行移除隔离属性的脚本。[Apple 官方图文说明](https://support.apple.com/zh-cn/102445) · [另一开源应用 PKP 的中文安装说明](https://github.com/tonyflux/pkp/blob/main/docs/INSTALL.md)，后者仅供对照系统界面，下载时请使用本文第 1 步。

```sh
shasum -a 256 ~/Downloads/Framepick-macOS.dmg
```

## 先用内置样片练习

- 点「样片」。默认先看疑似糊片，有同组照片时，左侧显示参考帧，右侧是待判断的照片。点击两边任意一处同步放大。没有可靠参照时可单张检查。
- **X** 确认右图模糊，**U** 放回好片，自动下一张。**Z** 撤销最近一次标记。疑似是基于预览图纹理的提示，低光、浅景深、运动和高噪点都可能误判。需要检查遗漏时点「全部」或「好片」。
- 点「相簿名」命名三个好片分类和糊片相簿。**1 / 2 / 3** 分到对应类别并前进。上方类别按钮用于筛选。每张照片当前仅有一个分类。
- **⌥1–5** 设星，**⌥0** 清星。X 会清除已有星级，重新给糊片打星也会取消糊片标记。数字分类与 Lightroom 星级互相独立。
- **C** 并排对比，方向键切换，**[ / ]** 在分组间切换。「全部」显示未分组的单张。重新导入同一组文件会尝试恢复分类、星级和进度。

## 照片图库和相簿（写入为实验功能）

- 只想筛相机卡时，点「导入照片」或拖入文件夹。递归读取子目录，不需要先授权照片图库。
- 点「照片图库」时，系统首次询问照片读写权限。允许后可选最近 500、最近 5,000、全部可访问照片或已有的普通相簿。拒绝后可在系统设置 → 隐私与安全性 → 照片中调整。应用不请求下载 iCloud 原件；系统无法提供本地预览时会跳过并显示数量。隐藏照片不参与。
- 分类完成后点「加入相簿…」，核对目标、各簿新增数量和磁盘导入数，再确认。只追加，**不会删除照片，也不会把照片从旧相簿移走**。同名多个相簿时请换一个唯一的名称。要避免其他软件导入的照片重复，已有图库项目请直接从「照片图库」选。
- 对相机文件同步时，需要另行确认将标记的磁盘文件复制到 Apple 照片图库，含元数据和配对原件。已开启 iCloud 照片时，Apple 可能将图库同步到云端。配对照片以 JPEG 为主、RAW 为备用资源向系统提交一次创建请求。Framepick 会记录成功导入的本机标识，再次追加前核对成员。改名、移动、其他工具导入或意外中断都可能影响去重。若只想在本地分类，跳过此步。

## Lightroom Classic（插件为实验功能）

1. 给需要导出的照片打星，按 ⌘E，选择独立目标目录并勾选 Lightroom Classic。会生成新的 Framepick 子文件夹。现有同名 XMP 在副本中更新评级，无法安全读取时会停止导出。原件和原旁车保持原样。
2. 在 Lightroom Classic 中用「添加」导入该文件夹内的副本，保留文件名和位置。专有 RAW 可使用同名 XMP。若要单独看到 JPEG，请先检查 Lightroom 导入首选项。JPEG、DNG 等格式通常需要内嵌元数据或直接设置目录评级。[Adobe 的说明](https://helpx.adobe.com/in/lightroom-classic/desktop/organize-photos-in-lightroom-classic/metadata-basics-actions.html)
3. 第一次到「文件 → 增效工具管理器」添加导出文件夹里的 Framepick.lrplugin。再到「图库 → 增效工具额外信息 → Apply Framepick ratings…」，选择副本旁边的 Framepick.tsv。确认更改数、覆盖已有星级数和未匹配数。只处理当前目录内路径完全匹配的副本。建议先在测试目录试几张。
4. 检查样本星级。自动测试验证了 XMP 和 Lua 接口逻辑，未在个人 Lightroom 目录中写入验证。

[反馈复现步骤](https://github.com/carloshuangspec/carloshuangspec.github.io/issues/new) 时请写系统版本、相机型号、格式、照片数量和卡在哪一步，不要提交私人照片、完整路径或图库文件。
