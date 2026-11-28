![icon](img/icon/chill_east.png)

# 自在东湖（ChillEast）

> **衍生版说明 / Derivative Notice**
>
> 本仓库是 [SoilZhu/ChillEast](https://github.com/SoilZhu/ChillEast) 的第三方修改版，
> 主要增加 Windows / Linux 桌面端适配。原项目版权归原作者所有；
> 原仓库未声明开源许可证，本仓库仅用于学习与技术交流，不构成再授权。
> 如需分发或商用，请先联系原作者：soilzhu80@gmail.com / Telegram @mintrainy。
>
> This is a third-party derivative of SoilZhu/ChillEast for learning purposes.
> All original rights belong to the original author. The upstream repository
> does not declare a license; this repository grants no additional rights.
>
> 本项目非湖南农业大学官方应用，与学校无关。

## 本分支改动

- Windows 桌面端构建与平台降级（WebView / 支付 / 扫码 / 更新）
- Windows 本地通知（含后台计划任务）
- Linux 纯 HTTP 课表同步
- 本地自定义头像（仅保存在本机）
- 记忆注入预算、按需检索、MCP 工具别名瘦身
- 文件原子写与损坏恢复修复

访问网页：[chilleast.soilzhu.su](https://chilleast.soilzhu.su)

使用 Flutter 编写的湖南农业大学第三方客户端，主力服务于本科生的日常生活。

> “自在”取“心境安闲、身心舒畅，不受拘束、不被世俗烦恼困扰的自由状态”之意，“东湖”则源自东湖街道办、东湖公园、东湖宿舍区、东湖食堂、东湖小区与夜市，故指代农大。

> 图标中的曲线来自学校南侧的浏阳河，河道在此处形成的“第七道湾”，呈“几”字形弯折。

# 下载

|系统|应用商店|Release|镜像(供中国内地网络环境下载)|
|---|---|---|---|
|Android|[咕咕咕]|[GitHub Release](https://github.com/soilzhu/ChillEast/releases/latest)|[Cloudflare R2](https://eastchill-apk.soilzhu.su/latest/app-release.apk)|
|iOS|[咕咕咕]|[咕咕咕]|[咕咕咕]|

# 关于项目

> ⚠️ 本项目完全 Vibe Coding 开发，请您谨慎考虑是否使用本应用。代码质量可能无法保证，Bug 可能较多。

> 🎉 欢迎各位同学前来贡献协助本项目。

> 📞 欢迎使用 Mac 和 iPhone 的同学参与 iOS 端构建调试！

一个尽可能好用点的湖南农大用的 App 。

### 目前已经使用原生 UI 实现的功能：
- 课程表（支持在线日历订阅与自定义颜色）
- 考试安排
- 图书馆
- 阳光服务（诉求反馈与进度查看）
- 空教室查询
- 作业列表
- 成绩查询
- 校园卡付款码
- 校园卡充值（支持微信与支付宝）
- 电费充值（支持双宿舍）
- 学习通通知
- 课程实况通知
- AI 助手
- WebVPN 链接转换
- 报修平台
- 平板分屏

### 目前使用 WebView 加载官方网页的功能：
- 学工系统
- 实时校车
- 长沙实时公交
- 场馆预约
- 教评系统
- 讲座预约
- 办事大厅

# 贡献者

![cr](https://contrib.rocks/image?repo=SoilZhu/ChillEast)

# 预览

| 首页 | 日程 | 课表 | 作业 |
| :---: | :---: | :---: | :---: |
| ![首页](img/screenshot/home_screen.png) | ![日程](img/screenshot/schedule.png) | ![课表](img/screenshot/timetable.png) | ![作业](img/screenshot/homework_list.png) |
| **通知** | **功能** | **付款码** |
| ![通知](img/screenshot/notification.png) | ![功能](img/screenshot/function_page.png) | ![付款码](img/screenshot/pay_code.png) |

# TODO
- [ ] 场馆预约的原生UI实现
- [ ] 学工系统的原生UI实现
- [ ] 实时校车的原生UI实现

# 感谢

灵感来源：[Life@USTC](https://github.com/Life-USTC/Life-USTC) ；

WebVPN 的链接转换则参考了 [spencerwooo/bit-webvpn-converter](https://github.com/spencerwooo/bit-webvpn-converter) ；

日语翻译部分由 @OIOooo 提供；

感谢 Flutter 社区开源的组件们，将会尽力同步于应用中的“开源声明”页面。

# 寻求帮助

- 邮件反馈： soilzhu80@gmail.com

- telegram 上联系： @mintrainy

- issue 反馈
