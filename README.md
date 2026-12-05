# TunnelDeck

本地优先的 Cloudflare Tunnel 管理工具，专为 Windows 打造。用图形界面替代一堆命令行，集中管理 `cloudflared` 隧道：新建、编辑、启停、查看日志、设置开机自启。

## 特性

- **本地管理**：直接读写 `~/.cloudflared/config.yml` 和每个隧道的 `<uuid>.json` 凭据，通过 `cloudflared tunnel run` 启动，不依赖 Cloudflare Zero Trust 远程托管。
- **统一面板**：一屏查看所有隧道的运行状态、域名映射、PID 与运行时长。
- **隧道编辑**：可视化编辑路由（域名 → 本地服务），自动校验配置、写入前备份、失败回滚。
- **后台托盘**：关闭窗口即最小化到托盘，托盘菜单可快速启停隧道。
- **开机自启**：应用自启 + 每个隧道独立自启开关。
- **安装 / 卸载**：按用户安装到 `%LOCALAPPDATA%\Programs\TunnelDeck`，卸载可选择性清理数据。
- **现代界面**：浅色 / 深色 / 跟随系统主题，无边框自绘标题栏。

## 技术栈

- Flutter (Windows desktop) + Dart
- `window_manager`、`tray_manager`、`http`、`yaml`

## 构建

需要 Flutter 3.41+ 与 Visual Studio 的 C++ 桌面开发组件。

```bash
flutter pub get
flutter build windows --release
```

产物位于 `build/windows/x64/runner/Release/`。

## 数据位置

| 内容 | 路径 |
| --- | --- |
| 托管隧道配置 | `%APPDATA%\TunnelDeck\tunnels\<name>.yml` |
| 隧道日志 | `%APPDATA%\TunnelDeck\logs\<id>.log` |
| 应用日志 | `%APPDATA%\TunnelDeck\app.log` |
| 内置 cloudflared | `%APPDATA%\TunnelDeck\bin\cloudflared.exe` |

本机已有的 `~/.cloudflared/config.yml` 会作为「默认配置」隧道显示，可读写但不可删除。

## 许可证

MIT
