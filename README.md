# WeBox Glass (iOS)

基于 SwiftUI 重构的多媒体客户端，内置**全局震动反馈**与**液体玻璃（Liquid Glass）界面**，支持 iOS 26 原生 `.glassEffect` 与 iOS 16–18 高光毛玻璃兼容渲染。

## 核心特性
- **全局震动反馈**：`HapticManager` + `LiquidGlassButtonStyle` + `GlobalHapticSwizzler`，覆盖按钮、Tab 切换、列表点击、滑块与播放器控制，可在设置页调节强度或开关。
- **液体玻璃视觉**：动态流光背景 + 多层折射毛玻璃卡片、胶囊导航栏与悬浮迷你播放器。
- **完整脚本与媒体支持**：
  - 内置 `podcasts.webox.js`（播客榜单与搜索）与 `radio.webox.js`（全球电台直播）
  - 支持导入自定义 `.webox.js` / `.js` 脚本
  - 支持 M3U8 / MP4 / 音频直链与本地媒体文件播放（含锁屏控制与后台播放）

## GitHub 云端自动打包 `.ipa`
1. 在 GitHub 新建仓库并推送本项目代码：
   ```bash
   git init
   git add .
   git commit -m "Initial WeBoxGlass"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
2. 打开仓库的 **Actions** 页面，等待 **Build Unsigned iOS IPA** 运行完成（也可手动点击 `Run workflow`）。
3. 在运行结果页面的 **Artifacts** 中下载 `WeBoxGlass-unsigned-ipa`，解压即可得到 `WeBoxGlass-unsigned.ipa`，使用 TrollStore / AltStore / SideStore 或个人证书签名安装。
