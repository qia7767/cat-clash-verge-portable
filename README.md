<h1 align="center">
  <img src="./src/assets/image/portable-cat.png" alt="Cat Clash 小蓝猫" width="128" />
  <br />Cat Clash
</h1>

<p align="center">小蓝猫 Windows 与 Linux 便携代理客户端</p>

<p align="center">
  <a href="https://github.com/qia7767/cat-clash-verge-portable/releases">下载</a> ·
  <a href="#与原版的主要区别">主要改动</a> ·
  <a href="#开发与来源">开发与来源</a> ·
  <a href="./LICENSE">GPL-3.0</a>
</p>

Cat Clash 是独立维护的便携客户端，以小蓝猫为标识，基于 [Clash Verge Rev](https://github.com/clash-verge-rev/clash-verge-rev) 改造并使用 Mihomo 内核。本项目不是上游官方版本。

## 与原版的主要区别

- **程序数据随目录携带**：配置、订阅、日志和网页运行时用户数据默认保存在程序旁的 `data/` 中。复制程序与该目录即可迁移个人配置，发布包不包含个人数据。
- **小蓝猫界面**：使用小蓝猫标识，精简侧栏文字及首页、设置页的上游导流入口。
- **保护已有代理**：启动时检测其他代理客户端或内核；发生冲突时提示用户，不启动本实例内核，也不自动修改已有系统代理。正常退出时清理本实例启动的内核。
- **系统服务可完全卸载**：Windows 和 Linux 的服务卸载提供保留服务数据和完全卸载选项。完全卸载会先检查其他用户数据及异常路径，再清理受支持的服务运行目录。
- **按需联网**：移除上游程序更新入口与自动更新；订阅更新、GeoData 更新及用户主动发起的网络测试仍可使用。
- **便携自启**：可通过设置创建当前副本的 Windows 启动项或 Linux 桌面自启项。移动程序前应先关闭自启，移动后在新位置重新开启。

## 下载与使用

从 [Releases](https://github.com/qia7767/cat-clash-verge-portable/releases) 选择对应平台的发布包。解压到可写目录后：

- **Windows x64**：运行 `clash-verge.exe`。轻量包使用系统 WebView2 Runtime；带固定运行时的包体积较大，运行时不会随系统自动更新。
- **Linux x86-64**：运行 `./cat-clash`，不要直接运行 `runtime/` 内部的程序。Linux 包以 Ubuntu 22.04 为构建基线，仍依赖操作系统提供的基础图形和系统库；实际兼容性取决于系统环境。

`data/` 可能包含订阅地址、节点和其他隐私数据，请勿上传或公开分享。备份与迁移前请先退出程序。

## 系统集成与限制

TUN、系统代理和开机自启会修改操作系统状态，并非完全无系统痕迹。Windows 沿用 Clash Verge Service 和 `C:\ProgramData\clash-verge-service`；Wintun 驱动可能被其他软件共用，完全卸载不会自动删除它。Linux 的完全卸载目前仅支持 systemd，通过一次管理员认证执行；其他环境不支持该选项。若检测到其他用户的服务数据或安全检查未通过，程序会保留相关数据并提示。

Linux 安装路径过长时，程序可能在当前用户的 `XDG_RUNTIME_DIR` 建立临时短路径符号链接，通信 socket 仍位于便携数据目录中。该链接通常由系统在会话结束时清理。

小蓝猫图标提取自 Clash for Windows，公开再分发授权尚待确认。

## 开发与来源

项目修改及构建记录见 [PORTABLE-DEVELOPMENT.md](PORTABLE-DEVELOPMENT.md)。Linux 便携启动脚本为 [scripts/portable-linux-launcher.sh](scripts/portable-linux-launcher.sh)，Linux 便携构建配置为 [src-tauri/tauri.linux-portable.conf.json](src-tauri/tauri.linux-portable.conf.json)。原项目说明保存在 [README-UPSTREAM.md](README-UPSTREAM.md)，提交历史保留上游贡献记录。

本项目遵循 [GPL-3.0](LICENSE)，上游作者及贡献者的版权和许可声明继续有效。
