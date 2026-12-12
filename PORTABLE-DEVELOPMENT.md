# Cat Clash 便携版开发说明

Cat Clash 基于 Clash Verge Rev，Windows 与 Linux 使用同一套源码。构建前需要 Node.js、pnpm、Rust、平台构建工具及项目的内核和服务辅助程序；这些依赖与编译产物不应提交到仓库。

## Windows x64

安装项目依赖和构建前置资源后，从项目根目录执行：

```powershell
pnpm install --frozen-lockfile
pnpm prebuild x86_64-pc-windows-msvc
pnpm exec tauri build --no-bundle --config src-tauri/tauri.portable.conf.json
```

配置中的 `beforeBuildCommand` 会设置 `VITE_PORTABLE=1` 并构建前端。若跳过前端构建，必须先以该标志重新生成 `dist`；否则可能把上游界面编入程序。轻量包使用系统 WebView2 Runtime；带固定运行时的包需包含完整、可重新分发的固定版运行时。

## Linux x86-64

在 Ubuntu 22.04 等兼容构建环境准备 Rust、Node.js、pnpm、GTK、WebKitGTK 4.1 等 Tauri 依赖与内核资源，然后执行：

```sh
pnpm install --frozen-lockfile
pnpm exec tauri build --bundles appimage \
  --config src-tauri/tauri.linux.conf.json \
  --config src-tauri/tauri.linux-portable.conf.json \
  --config '{"bundle":{"createUpdaterArtifacts":false}}'
```

将生成的 AppImage 解包为便携目录中的 `runtime/`，把 `scripts/portable-linux-launcher.sh` 复制到同一目录并命名为 `cat-clash`，赋予执行权限。运行该启动脚本，不能直接运行 `runtime/` 内部程序。Ubuntu 22.04 构建以 glibc 2.35 为基线，兼容性仍取决于目标机器的基础系统和图形库。

## 数据与系统集成

Windows 程序和 Linux 启动脚本把配置、订阅和日志放在程序旁的 `data/`；发布包和源码归档不得包含用户的 `data/`。Linux 路径过长时会在当前用户的 `XDG_RUNTIME_DIR` 创建指向数据目录的临时短链接。

系统代理、开机自启和 TUN 服务属于系统集成。Windows 服务仍与 Clash Verge 共用，完全卸载需要 UAC，且不会删除可能共用的 Wintun 驱动。Linux 完全卸载仅支持 systemd，通过一次管理员认证执行。若存在其他用户数据、路径异常等情况，清理会拒绝或保留相关文件。

## Git 与验证

不要提交个人订阅、日志、`data/`、`temp/`、构建目录或打包产物。当前项目不需要自动安装上游 Husky 钩子；已有检出可按本地环境配置 `core.hooksPath`，但这不应影响其他项目。

提交前至少运行与修改相关的前端类型检查、平台构建和必要的功能验证。Windows 服务及 TUN 已在本机测试；Ubuntu 22.04 和 Arch 的 TUN 服务安装、转发与完全卸载曾进行实际测试，但不能据此保证所有系统、发行版或其他代理软件组合均可用。
