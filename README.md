<h1 align="center">
  <img src="./src/assets/image/portable-cat.png" alt="Cat Clash 小蓝猫" width="128" />
  <br />
  Cat Clash
</h1>

<p align="center">小蓝猫 Windows 便携代理客户端</p>

<p align="center">
  <a href="https://github.com/qia7767/cat-clash-verge-portable/releases">下载预览版</a>
  ·
  <a href="#开发与来源">开发与来源</a>
  ·
  <a href="./LICENSE">GPL-3.0 许可证</a>
</p>

Cat Clash 是独立维护的 Windows x64 便携代理客户端，以小蓝猫为标识，基于 [Clash Verge Rev](https://github.com/clash-verge-rev/clash-verge-rev) 改造，使用 Mihomo 内核。它不是原项目的官方版本。

## 下载与使用

前往 [Releases](https://github.com/qia7767/cat-clash-verge-portable/releases) 下载预览版，解压后运行 `clash-verge.exe`。轻量包需要系统安装 WebView2 Runtime；完整版包含固定版 WebView2，固定版不会自动更新。

配置、订阅、日志和 WebView2 用户数据保存在程序旁的 `data` 文件夹中。发布包不包含该目录；请勿上传自己的 `data`。备份或迁移时，先退出程序，再复制此目录。

## 当前限制

- 这是预览版，服务模式、TUN、多个实例及系统代理的隔离仍需进一步验证。
- 当前 Windows 服务仍沿用 Clash Verge Service，使用 `C:\ProgramData\clash-verge-service` 和系统服务管理；它尚不是与原项目完全隔离的独立服务。
- 程序不会使用原项目的程序自动更新，GeoData 和订阅等用户主动使用的联网功能仍然存在。
- 小蓝猫图标提取自 Clash for Windows，公开再分发授权尚待确认。

## 开发与来源

项目的修改和构建记录见 [PORTABLE-DEVELOPMENT.md](PORTABLE-DEVELOPMENT.md)。原项目说明保存在 [README-UPSTREAM.md](README-UPSTREAM.md)，提交历史保留上游贡献记录。本项目遵循 [GPL-3.0](LICENSE)；原作者及贡献者的版权和许可声明继续有效。
