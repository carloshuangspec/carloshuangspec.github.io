# Carlos · AI 产品工程作品集

[打开交互演示](https://carloshuangspec.github.io/) · [微信推送](https://carloshuangspec.github.io/#delivery) · [连拍选片](https://carloshuangspec.github.io/#burst) · [原图检查](https://carloshuangspec.github.io/#source) · [VPS 故障回放](https://carloshuangspec.github.io/#routes)

这是一个零运行时依赖的静态作品集。所有交互都在浏览器内执行。无需登录，演示不访问真实收件人、相册或服务器。

## 先试一个失败场景

在微信推送页选择「第二端失败」。第一端已经受理，整批重试有可能让它收到第二条。切换到「资格无法确认」，比较为什么此时连文案生成也要停下。

```mermaid
flowchart LR
  A[定时触发] --> C{创建当日 Git 标签}
  B[外部触发] --> C
  C -->|已确认新建| D[生成一份消息]
  C -->|冲突| E[读回并核对标签]
  E -->|已存在| F[退出重复任务]
  E -->|无法确认| G[停止并复核]
  D --> H[依次提交两端并分别记录结果]
  H -->|部分失败| G
```

## 代码和样例

- [site.js](site.js) 负责交互，包含三种模拟投递情境、选片与 XMP 下载、分辨率判断和十轮路径回放。
- [samples.js](samples.js) 包含三组预设特征对应的示例结果及去标识化的网络演练记录。[burst.png](burst.png) 是用 OpenAI 图像生成工具制作的虚构连拍。图片与评分是两个独立示例。
- [index.html](index.html) 和 [site.css](site.css) 负责页面结构与样式。本地直接打开 index.html 即可，也可运行 `python3 -m http.server 8000 --bind 127.0.0.1` 后访问 `http://127.0.0.1:8000`。

## 项目来源与范围

- 推送演示根据 [WeChat Daily 的日期领取逻辑](https://github.com/carloshuangspec/wechat-ldr-daily-push/blob/bd1d2d96d7cd76f05a4524a8222f21947b227e60/src/daily_claim.py) 和 [配对投递测试](https://github.com/carloshuangspec/wechat-ldr-daily-push/blob/bd1d2d96d7cd76f05a4524a8222f21947b227e60/tests/test_paired_delivery.py) 编写。257 项测试是该版本在隔离环境运行的 Python 测试，包含 26 项资格与双端投递测试。网页使用模拟状态和虚构消息，不调用生产接口。
- 影像案例来自 CameraRoll-LR 与 ATELIER。原工作流使用 Apple Vision、Lightroom、GPT 与 ComfyUI。网页只演示判断与导出，不打包这些软件、模型或私人数据。
- VPS 页面回放一次隔离实验。每轮请求独立发起，数据不能用来推算生产可用率。
- 本网站以 AI 协作方式开发，使用原生 HTML、CSS、JavaScript 和 GitHub Pages。没有引入第三方脚本、字体、跟踪器或远程图片。

[MIT](LICENSE) 适用于本仓库的原创网页代码。演示图片、项目名称、外部仓库与第三方产品不在该代码许可范围内。
