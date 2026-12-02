# Lucid Timer 0.1.0 (Build 6) Beta — Release Notes

- **版本**：0.1.0 (Build 6) — Internal Beta
- **Bundle ID**：`com.future.lucidtimer`
- **应用分类**：Utilities（`public.app-category.utilities`）
- **目标架构**：Apple Silicon（`arm64`）
- **最低系统要求**：macOS 14.0 或更高版本

## 核心功能

1. 顶部菜单栏常驻计时器图标（`LSUIElement` 无 Dock 图标）。
2. 支持同时创建和运行多个独立计时任务。
3. 独立桌面悬浮计时器窗口（始终置顶、跨空间可见）。
4. 悬浮计时器支持任意位置鼠标拖动。
5. 透明磨砂玻璃质感背景（`NSVisualEffectView`）。
6. 圆形进度环与实时平滑进度动画。
7. 鼠标悬停时显示暂停/继续与关闭按钮及总时长标签。
8. 倒计时秒数数字翻滚过渡效果。
9. 默认 5 秒预备倒计时（`GET READY` 5-4-3-2-1）。
10. 支持 `Start now` 立即开始模式；开启 5 秒预备的任务在完成后点击播放按钮重新开始时，同样会执行 5 秒预备倒计时。
11. 预备倒计时提示音（`Tink`）。
12. 正式开始提示音（`Glass`）。
13. 计时结束 Echo Chime 专属音效（内置于应用 `Resources`）。
14. 支持暂停、继续、删除以及完成后重新开始。
15. **重复执行次数显示**：任务完成后点击左下角播放按钮重新开始时，悬浮窗顶部与菜单栏卡片自动显示当前执行次数（`2次`、`3次`……）。
16. 多任务增加或删除时菜单栏弹窗高度自动展开/收缩。
17. 支持自然语言时间输入（如 `30 sec`、`25 min`、`1 hr`、`1 hr, 20 min, 10 sec` 等）。

## 本次更新（Build 6）

- 任务倒计时完成后，悬浮窗与菜单栏卡片居中显示 **`休息中...`** 并开始正向累计休息时长（`00:00`、`00:01`……），点击播放开始下一轮时自动清零；鼠标悬停在休息中的悬浮窗上时，下方切换显示该任务设定时长（如 `1 min`）。
- 去掉悬浮窗完成态下多余的 `Done` 英文提示（暂停状态仍保留 `Paused`）。
- 继承 Build 4：输入时间回车创建任务后菜单栏弹窗自动隐藏；再次点击顶部菜单栏图标时重新显示。
- 继承 Build 3：5 秒预备倒计时（`5 sec prep`），且开启 5 秒预备的任务完成后点击播放按钮重新开始时同样先执行 5 秒预备倒计时。
- 继承 Build 2：修复悬浮窗总时长截断秒数问题，并新增任务重复执行次数显示（`2次`、`3次`……）。

## 签名、公证与已知限制

- **签名方式**：当前采用 **Ad-Hoc（`-`）本地签名 + Hardened Runtime**。
- **公证状态**：**未公证（Not Notarized）**。本机当前未登录付费 Apple Developer Program 团队且无 `Developer ID Application` 证书，因此未进行 Apple 公证。
- **影响说明**：通过网络传输给测试朋友后，首次打开会触发 macOS Gatekeeper 提示，需按 `README.md` 中的“系统设置 → 隐私与安全性 → 仍要打开”流程放行一次。若未来公开发布，建议升级为 **Developer ID Application 签名 + Apple Notarization + Stapling**。
- **架构限制**：当前仅包含 `arm64`（Apple Silicon）二进制，不支持 Intel Mac。

## 音频资源许可说明

应用内打包的计时结束音效 `freesound_community-echo-chime-chime-89653.mp3`（Echo Chime Chime by husky70 / Pixabay）仅作为应用内集成的计时完成提示音使用，不作为独立音频资产分发。
