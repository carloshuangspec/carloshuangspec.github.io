# Carlos · AI 产品工程

[影像工坊](https://carloshuangspec.github.io/#studio) · [微信推送](https://carloshuangspec.github.io/#delivery) · [连拍选片](https://carloshuangspec.github.io/#burst) · [原图检查](https://carloshuangspec.github.io/#source) · [VPS 演练](https://carloshuangspec.github.io/#routes)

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
- [site.js](site.js) 和 [samples.js](samples.js) 包含推送防重模拟、虚构连拍与 Lightroom XMP、分辨率检查和隔离故障演练。推送项目测试数字来自原项目固定版本的离线测试。

[MIT](LICENSE) 覆盖本仓库原创网页代码。演示素材、第三方产品和模型另计。本项目没有打包外部模型、私有网关或真实业务数据。
