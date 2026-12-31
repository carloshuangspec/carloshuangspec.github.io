# Framepick

**[Framepick for Mac · 下载原生应用](https://carloshuangspec.github.io/mac/)** · [20 秒操作演示](https://carloshuangspec.github.io/Framepick-demo.mp4) · [打开网页版](https://carloshuangspec.github.io/#burst) · [发布记录](https://github.com/carloshuangspec/carloshuangspec.github.io/releases)

一组连拍，留下最值得复核的几张。直接拖入照片，按文件名或画面检索，查看大图后导出五星 XMP、原图副本或 JSON 清单。初始三张照片是 AI 合成样片，实际评分与导入文件共用同一套本地规则。

## Mac 原生版

macOS 13+，支持 Apple Silicon 和 Intel。先复核疑似糊片，用 X / U 判断，按 1 / 2 / 3 分类到自定义相簿。支持 Apple 照片、RAW + JPEG 配对、按拍摄时间自动分组和 Lightroom Classic 交接。已使用临时签名，未经 Apple 公证。[安装教程](macOS/INSTALL.zh-CN.md) · [Swift 源码与构建](macOS/)

## 网页版安装和离线运行

- 网页版第一次联网打开后，等到「离线就绪」。使用浏览器的安装选项或添加到主屏幕。断网后可重新打开。浏览器清理站点缓存后需联网重建。
- [单文件网页版](https://github.com/carloshuangspec/carloshuangspec.github.io/releases/download/v1.0.0/Framepick.html)可用浏览器直接打开，首次使用也无需网络。可用 Python 3.9+ 在仓库根目录运行 `python3 build_offline.py Framepick.html` 构建当前版本。构建器只读取明确列出的公开资源。
- 开发环境运行 `python3 -m http.server 8000 --bind 127.0.0.1`，访问 `http://127.0.0.1:8000/`。部署为 GitHub Pages 静态站点时需一并发布服务工作线程及清单。修改缓存资源时同步递增 `sw.js` 中的缓存版本。
- 本工具不读取图库数据库。每批 1–100 张，每张上限 48 MB。JPEG、PNG、WebP 优先，HEIC、AVIF 取决于浏览器。导入的文件仅存在于当前页面会话，替换或刷新前先导出。原图副本保留原有元数据，一次最多 256 MB。避免覆盖同名 XMP。

## 本地检索与推理

[app.js](app.js) 从最长边 800 px 的缩略图生成 192 × 192 采样图。亮度网格为 12 × 12，按各格亮度的平均绝对差和 RGB 均值差，以 75:25 计算画面距离，越小越近。「找相似」以当前帧为参照，文本框支持多个空格分隔的文件名或特征关键词，如 `横图 偏暗`。每批按一组连拍比较，无需下载权重。

边缘细节占 70%，曝光占 30%。同分时细节高者优先，再按导入顺序。质量低、亮度异常或细节低于组内峰值 85% 的照片进入复核。它衡量纹理和曝光，噪点、复杂背景和主体运动可能影响结果，不做人脸识别、语义理解或自动删除。导入照片的 XMP 只设置五星，内置样片保留示例调色。批量导出使用无损 ZIP，重名文件加序号。

## 可选模型接口

点「模型复核」，输入完整 Chat Completions 地址、模型 ID 与该服务签发的临时 API Key。兼容指请求格式相同，各服务的密钥不互通。只在本次请求使用，关闭弹窗即清空。建议按需使用低权限、低额度的临时密钥，长期服务密钥保存在自己的后端。不要在公共仓库保存密钥。

- 仅主动点击发送时，以 JSON POST 到指定 HTTPS 地址，例如 `https://your-host.example/v1/chat/completions`。本机可用 `http://127.0.0.1:端口/v1/chat/completions`，本机免鉴权服务可以留空密钥。浏览器需允许访问，服务需支持 CORS 和 Authorization。若托管页受限，优先使用本机 HTTP 版本。已安装且可在断网下提供上述接口的本机模型也能接入。
- 请求只含模型 ID、固定提示和筛选结果中至多 12 张照片的编号、细节、亮度、剪切比例。服务端可见正常请求的网络信息。密钥用 Bearer 请求头传递。拒绝 URL 内凭据、重定向和查询参数，不写网页持久存储，不缓存接口回复。
- 读取 `choices[0].message.content` 内的 JSON，例如 `{"id":2,"reason":"同分下细节更高"}`。返回编号必须属于候选集合。25 秒超时，失败时保留本地选择。外部服务的响应及计费由服务商决定。

## WeChat

[微信简报](https://carloshuangspec.github.io/#delivery) 可离线编辑三个文本字段，导出 `brief.json`。网页只负责预览和导出，双端异常演练使用模拟数据。真实提交使用独立的 [send_brief.py](send_brief.py)，只支持有相应权限的公众号或测试号模板。每次仅发送给一个已授权接收的 OpenID。

1. 创建模板并核对字段 `{{title.DATA}}`、`{{body.DATA}}`、`{{note.DATA}}`。按账号要求配置 IP 白名单。
2. 将脚本和简报放在同一目录，执行 `python3 send_brief.py brief.json`。默认仅检查格式，不读取凭据、不联网。
3. 在自己的运行环境安全注入 `WECHAT_APP_ID`、`WECHAT_APP_SECRET`、`WECHAT_TEMPLATE_ID`、`WECHAT_OPENID`。确认模板与收件人后执行 `python3 send_brief.py brief.json --send`。真实发送需要联网。脚本请求 stable_token 和模板发送接口，微信接口受理后还需在手机上验收。
4. 本机默认在 `~/.framepick/briefs` 独占创建同账号、模板、收件人、内容的状态记录。有记录即停止，拒绝或超时保留记录供人工核查，不自动重试。多台设备间不共享此状态。脚本不提供后台定时服务。
5. `python3 -B -m unittest test_brief` 运行离线测试。测试替换了微信网络调用，不会发送消息。

## 其他工具

[原图检查](https://carloshuangspec.github.io/#source) 可读取文件短边或手动比较尺寸。[网络检测](https://carloshuangspec.github.io/#routes) 仅在点击后向输入的 HTTPS 地址发一次 HEAD，依赖 CORS。下方故障切换演练使用示例记录。

## Studio

短片团队换人改稿时，接手人需要知道用的是哪张参考图、改过哪些细节、镜头怎么走。ATELIER 用一份小型 JSON 传递这些选择。要验证的假设是，接手人只靠配方就能重现镜头。可比较用截图交接和用配方交接时的还原用时与追问次数。

原工作流涉及 GPT 批量生图、ComfyUI 人像调整和 Muse 视频实验。这里开源的是独立的浏览器演示。两张四宫格均为 OpenAI 图像工具生成的虚构成年人。可下载的提示词按单张图整理，便于在自己的工具中试用，生成结果会有差异。

1. 在 [影像工坊](https://carloshuangspec.github.io/#studio) 选择角色与光线，调整眼睛、下颌和嘴角，切换原图对照。
2. 选择缓推、拉远或横移。支持录制的浏览器能导出 4 秒无声短片。
3. 导出配方，在另一台设备打开同一页面并导入，或保存以下示例为 `shot.json` 试用。

```json
{"version":1,"pilot":"b","look":2,"eyes":30,"jaw":-20,"smile":40,"move":"slide"}
```

v1 仅接受上述七个字段，文件上限 4 KB。角色为 `a/b`，光线序号 0–3，三项调脸值均为 −100 至 100 的整数，运镜为 `push/pull/slide`。配方引用内置样片，只用于本演示。播放、录制和配方校验均在本机运行。

## 复用与贡献

仓库不需要安装依赖。在根目录运行 `python3 -m http.server 8000 --bind 127.0.0.1`，打开 `http://127.0.0.1:8000/#studio`。

- [studio.js](studio.js) 的 `shapePortrait` 按样片标注做局部像素重采样，`draw` 根据时间绘制镜头，`validRecipe` 校验配方。
- 一个适合上手的贡献是改进手机上的调脸对照。请用内置样片附上复现步骤、浏览器和预期结果，确认上面的 v1 示例仍能恢复 B03、三项调节值与横移。
- [site.js](site.js) 和 [samples.js](samples.js) 包含推送防重模拟、虚构连拍与 Lightroom XMP、分辨率检查和隔离故障演练。

[MIT](LICENSE) 覆盖本仓库原创代码。演示素材、第三方产品和模型另计。本项目没有打包外部模型、私有网关或真实业务数据。
