<img src="docs/DiskIsle.png" alt="DiskIsle 盘屿应用图标" width="128" height="128">

# DiskIsle（盘屿）for macOS

用一张交互式矩形树图找出最占空间的文件和文件夹。**方块越大，占用越多。** 扫描过程中就能进入目录、筛选文件，最后在访达中定位原文件。扫描只读取元数据，分析在本机完成，应用没有直接删除文件的操作。

**macOS 14 或更高版本** · Apple Silicon 与 Intel 通用 · 中文界面 · 浅色与深色外观 · [MIT 许可](LICENSE)

[下载安装](#下载安装) · [第一次扫描](#第一次扫描) · [组合筛选](#组合筛选) · [快捷键](#快捷键) · [从零构建](#从零构建) · [常见问题](#常见问题)

![深色模式下的矩形树图，左侧按目录显示空间占用，右侧列出占用排行](docs/screenshots/treemap.png)

*本文截图均来自 macOS 版实际运行界面，使用同一个示例目录「创作素材库」。28 个文件共占 836 MB，其中「视频项目」占用最多，达到 309 MB。*

本项目参考 Windows 版 [SpaceSniffer](https://www.uderzo.it/main_products/space_sniffer/) 的公开交互设计独立开发，与 Uderzo Software 无隶属关系。

## 下载安装

打开 [GitHub Releases 最新版本](https://github.com/RichardThunder/diskisle/releases/latest)，在 **Assets** 中任选一种安装包。三种格式包含同一个应用，无需重复安装。仅使用应用时无需安装 Xcode。GitHub 自动生成的 `Source code` 压缩包供自行构建使用。

| 下载 | 适合场景 |
| --- | --- |
| [DiskIsle-macOS.dmg](https://github.com/RichardThunder/diskisle/releases/latest/download/DiskIsle-macOS.dmg) | 推荐。用访达拖放安装 |
| [DiskIsle-macOS.pkg](https://github.com/RichardThunder/diskisle/releases/latest/download/DiskIsle-macOS.pkg) | 用系统安装向导安装到 `/Applications` |
| [DiskIsle-macOS.zip](https://github.com/RichardThunder/diskisle/releases/latest/download/DiskIsle-macOS.zip) | 解压后自行选择存放位置 |

### 核对下载文件

从同一个版本下载 [SHA256SUMS.txt](https://github.com/RichardThunder/diskisle/releases/latest/download/SHA256SUMS.txt)，与安装包一起放到「下载」目录。打开「终端」，以下命令以 DMG 为例，只检查这一份文件。

```sh
cd "$HOME/Downloads"
grep '  DiskIsle-macOS.dmg$' SHA256SUMS.txt | shasum -a 256 -c -
```

如果下载了 PKG 或 ZIP，把命令中的 `.dmg` 改成 `.pkg` 或 `.zip`。看到 `OK` 表明文件与该版本的校验值一致。若提示失败，先检查文件名和版本，重新下载后再核对。校验值用于核对文件完整性，无法证明开发者身份。

### 用 DMG 安装

1. 双击 `DiskIsle-macOS.dmg`，等待访达打开磁盘镜像。
2. 将 `DiskIsle.app` 拖到旁边的 `Applications` 文件夹，等待复制完成。
3. 在访达侧边栏推出 DiskIsle 镜像，然后从「应用程序」打开 DiskIsle。

### 用 PKG 或 ZIP 安装

- **PKG**　双击安装包，按提示选择「继续」和「安装」。系统可能要求管理员确认。安装完成后，从「应用程序」启动。
- **ZIP**　双击解压，把 `DiskIsle.app` 拖到「应用程序」。如果只想供当前用户使用，也可放在个人目录的 `~/Applications` 中。

### 首次打开与权限

当前版本使用本地 ad hoc 签名，PKG 未签名，发布包未经 Apple 公证。macOS 可能会提示无法验证开发者。

- 如果已核对来源并愿意信任该版本，先尝试打开一次，再前往「系统设置 → 隐私与安全性」，查看是否有针对该应用或安装包的「仍要打开」选项。详见 [Apple 关于打开外部来源应用的说明](https://support.apple.com/zh-cn/102445)。
- 如果系统提示文件损坏或包含恶意软件，请停止安装并核实来源。也可审阅代码后[自行构建](#从零构建)。
- 首次扫描桌面、下载、文稿或外接卷时，按需要授予对应位置的读取权限。普通文件夹扫描无需预先开启完全磁盘访问权限。

**从 v1.0.0 升级**　项目从 v1.0.1 起更名为 DiskIsle（盘屿）。新版使用独立的应用标识，可与旧版 SpaceSniffer.app 并存。按上面的步骤安装并启动 DiskIsle，按需重新授权。确认新版可用后，可以退出并移除旧版。

**更新与卸载**　更新前用 ⌘Q 退出，下载新版并替换原应用。卸载时退出应用，把 DiskIsle.app 移到废纸篓。自行导出的 CSV 会保留在原位置。

## 第一次扫描

以图中的「创作素材库」为例，找出超过 50 MB、至少 90 天未修改的 MOV 和 MP4 视频。也可以用自己的「下载」目录试一遍。

1. 把素材文件夹拖入起始页，或按 ⌘O 选择位置。在系统选择器中按 ⇧⌘G 可以直接输入路径。
2. 等待矩形逐渐出现。先观察大块，再双击感兴趣的文件夹。若要在整个素材库中查找，按 ⇧⌘↑ 回到扫描根目录。
3. 按 ⌘F 输入 `*.mov;*.mp4;>50mb;>=90d`。图块和详情栏会按匹配的文件重新计算。筛选只处理缓存的扫描结果。
4. 单击一个文件，在右栏核对大小和修改时间。双击文件或右键选择「在访达中显示」，确认它的位置和用途。
5. 如需保留清单，等扫描完成后按 ⌘E 导出 CSV。清空筛选框可恢复完整视图。

### 浏览树图和列表

| 操作 | 效果 |
| --- | --- |
| 单击目录块或目录标题 | 选中目录。空间足够时，在原位置多展开一层 |
| 双击目录 | 将该目录放大到整个视图。用顶部路径栏返回任意祖先目录 |
| 悬停在图块上 | 查看名称、路径和占用大小 |
| 单击斜纹区域 | 切到该目录的完整列表，查看合并显示的小项目 |
| 使用工具栏的 − 和 + | 调整同时显示的目录层级，范围为 1 到 8 |
| 打开右侧详情栏 | 查看所选项目的占比、文件数、修改日期和子项排行。取消选择后显示当前目录 |
| 打开「显示与扫描选项」 | 切换磁盘占用与文件大小，选择按目录、按文件类型或经典配色 |

双击「视频项目」，按 ⌘L 切换到列表。「海岸日记.mov」占该目录的 **50.2%**。文件名旁的红点和绿点是[临时标记](#临时标记)，方便之后再找。

![视频项目目录的列表视图，展示六个文件的大小、占比、颜色标记和右侧排行](docs/screenshots/list.png)

**停止与刷新**　扫描中按 ⌘R 会停止并保留部分结果。再次按 ⌘R 会从最初选择的位置重新扫描。默认检测到文件变化时只提示刷新。启用「内容变化时自动重扫」后，应用会合并短时间内的变化，再重扫整个所选位置。频繁写入的大目录建议手动刷新。

**导出范围**　⌘E 导出当前浏览目录及其符合筛选条件的后代。仅选中一个子目录不会缩小导出范围，需要先双击进入。UTF-8 CSV 包含绝对路径、类型、磁盘占用、文件大小、文件数和 UTC 修改时间。分享前请检查路径中是否包含用户名或私人文件名。

## 组合筛选

回到扫描根目录，输入 `*.mov;*.mp4;>50mb;>=90d`。示例中只有 **3 个文件** 符合条件，共占 **310 MB**。其中两个在「视频项目」，另一个在「导出预览」。切换到「按文件类型配色」后，视频统一显示为紫色。

![浅色树图显示组合筛选结果，海岸日记、城市漫游和样片分布在两个目录中](docs/screenshots/filter.png)

用英文或中文分号分隔条件。名称匹配不区分大小写。`*` 匹配任意长度的字符，`?` 匹配一个字符。下列示例可以直接粘贴到筛选框。

| 筛选条件 | 显示内容 |
| --- | --- |
| `report` | 名称包含 report 的文件，以及名称包含 report 的目录中的文件 |
| `IMG_????.jpg` | IMG_ 后跟四个字符的 JPG 文件 |
| `*.jpg;*.heic;>5mb` | 超过 5 MB 的 JPG 或 HEIC 图片 |
| `/Downloads;>=1gib` | 目录名包含 Downloads 的目录树中至少 1 GiB 的文件 |
| `>30d;<1year` | 修改时间距今超过 30 天且不足一年 |
| `:red;>100mb` | 带红色标记且超过 100 MB 的文件 |

在条件前加 `|` 可排除匹配项。例如 `*.mov;>6months;|draft*` 会排除以 draft 开头的 MOV 文件，`|/node_modules` 排除目录名包含 node_modules 的子树，`|:all` 只保留未标记项。

- **组合规则**　多个正向文件名和颜色条件只需命中一个。多个正向目录条件也只需命中一个。大小、时间和排除条件须同时满足。因此 `*.zip;:red` 会同时列出 ZIP 文件和红色标记项。
- **大小**　支持 `>`、`>=`、`<`、`<=`。按当前选定的统计方式比较每个文件。省略单位时按字节计，`MB` 为 1,000,000 字节，`MiB` 为 1,048,576 字节。也支持 KB、GB、TB 及对应的二进制单位。
- **时间**　比较的是距上次修改的时长。`<7d` 表示最近七天，`>7d` 表示超过七天。`m` 是分钟，`mb` 是兆字节。一个月按 30 天，一年按 365 天计算。

### 临时标记

右键图块或用详情栏选择颜色。树图有键盘焦点时，用 1、2、3、4 分别切换红、黄、绿、蓝标记，0 清除单项标记。筛选时可用 `:red`、`:yellow`、`:green`、`:blue` 或 `:all`。

标记目录后，后代在筛选时继承颜色。标记仅在当前扫描会话内有效，不写入访达标签。返回起始页、切换扫描位置或关闭窗口会清空标记。

## 快捷键

| 快捷键 | 操作 |
| --- | --- |
| ⌘N / ⌘O / ⌥⌘O | 新窗口、选择文件夹、返回起始页 |
| ⌘R | 停止扫描或重新扫描 |
| ⌘[ / ⌘] | 后退、前进 |
| ⌘↑ / ⇧⌘↑ | 上一级、扫描根目录 |
| ⌘− / ⌘+ | 减少、增加树图层级 |
| ⌘F / ⌘L / ⌘I | 聚焦筛选框、切换树图与列表、显示或隐藏详情 |
| ⌘E / ⌘? | 导出 CSV、查看使用指南 |

## 从零构建

### 1. 准备开发环境

使用 Mac，安装与本机 macOS 版本兼容的 [Xcode](https://developer.apple.com/xcode/)。首次打开 Xcode，完成许可确认和附加组件安装。项目使用 Swift Package Manager，`Package.swift` 声明 Swift 工具版本 5.9，部署目标为 macOS 14，无第三方包依赖。无需安装 Homebrew 或 CocoaPods。

在「终端」运行以下命令，确认能找到 Git、Swift 和 macOS SDK。

```sh
git --version
xcode-select -p
xcodebuild -version
swift --version
xcrun --sdk macosx --show-sdk-path
```

如果已安装完整 Xcode，但 `xcodebuild` 提示当前路径指向 Command Line Tools，可以在当前终端窗口指定 Xcode。若 Xcode 安装位置不同，请替换实际路径。

```sh
export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
xcodebuild -version
```

### 2. 下载源码并运行测试

在准备存放项目的目录中执行以下命令。默认获取主分支最新源码。

```sh
git clone https://github.com/RichardThunder/diskisle.git
cd diskisle
swift test
```

后续命令都在项目根目录执行。测试使用临时目录，覆盖文件遍历、链接去重、稀疏文件、取消、筛选、布局、导出和导航。检查各测试套件是否均为 `0 failures`。

### 3. 构建并启动应用

```sh
./Scripts/build-app.sh
open dist/DiskIsle.app
```

脚本编译 arm64 与 x86_64 两种架构，生成图标，复制许可文件，进行本地签名和验证。生成的 `dist/DiskIsle.app` 可直接运行，`dist/DiskIsle-macOS.zip` 可用于复制到其他 Mac。需要安装时，用访达将应用拖到「应用程序」。

想验证构建结果，可以检查架构和签名，再新开一个进程扫描项目自己的 Sources 目录。

```sh
lipo -archs dist/DiskIsle.app/Contents/MacOS/DiskIsle
codesign --verify --deep --strict --verbose=2 dist/DiskIsle.app
open -n dist/DiskIsle.app --args --scan "$PWD/Sources"
```

第一条命令应列出 `arm64` 和 `x86_64`，最后一条应显示源码目录的树图。日常调试也可以在 Xcode 中打开 `Package.swift`，选择 DiskIsle 和 My Mac，按 ⌘R 运行。

### 4. 制作安装包（可选）

```sh
./Scripts/package-release.sh
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

打包脚本会自动调用构建脚本，创建并检查 DMG 和 PKG。`dist/` 下会有应用、三种下载包及 `SHA256SUMS.txt`。校验时三个包均应显示 `OK`。脚本不包含 Developer ID 签名或 Apple 公证步骤。

## 常见问题

**为什么扫描合计和访达显示的已用空间不同？**

默认「磁盘占用」使用 `st_blocks × 512`，「文件大小」使用 `st_size`。稀疏文件、压缩文件和云端占位文件的两者可能相差很大。目录按所含普通文件求和，不计目录自身元数据。整卷概览还会显示系统报告的可用空间。APFS 快照、共享数据块、系统开销和访问限制都可能造成差额。文件占用合计不能直接当作可回收空间。

**为什么有些目录和文件没有显示？**

扫描包含隐藏文件和应用包内部目录。零字节文件没有图块，清空筛选后用 ⌘L 查看列表。扫描不会跟随目录内的符号链接，跳过特殊文件与其他卷的挂载点。硬链接按设备和 inode 去重，计入首次遍历到的路径。启动盘扫描排除 `/System/Volumes` 和 `/Volumes`，外接磁盘请单独选择。

**出现「无法读取」怎么办？**

点击底部警告查看前 100 条错误。先确认磁盘仍然连接、路径仍然存在。如果确实需要查看受保护目录，可在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中添加当前使用的 DiskIsle.app，退出并重新打开后重扫。只在需要时授予该权限。

**筛选后为什么一片空白？**

筛选保留当前浏览位置。先清空条件，再按 ⇧⌘↑ 返回扫描根目录。若正在扫描，请等待所需目录被读取。网络卷可能无法及时通知文件变化，可按 ⌘R 手动重扫。

## 项目结构与参考

| 位置 | 职责 |
| --- | --- |
| [DiskWalk](Sources/DiskWalk) | 用 C 封装 Darwin 目录遍历，读取文件元数据和错误 |
| [DiskCore](Sources/DiskCore) | 后台扫描、不可变子树复用、筛选、Squarified Treemap 布局与 CSV 导出 |
| [DiskIsle](Sources/DiskIsle) | SwiftUI 窗口和导航、AppKit 树图绘制和鼠标交互、FSEvents 变化通知 |
| [Tests](Tests) | 扫描引擎与窗口会话测试 |
| [Scripts](Scripts) | 应用图标、通用二进制构建与安装包制作 |

交互设计参考原作的[功能介绍](https://www.uderzo.it/main_products/space_sniffer/features.html)和[操作技巧](https://www.uderzo.it/main_products/space_sniffer/tips_and_tricks.html)。每个窗口独立扫描，当前版本不支持原版快照格式、NTFS 备用数据流或自定义导出脚本。已在 Apple Silicon 上完成实机测试，Intel 架构已通过构建检查，尚未实机验证。

## 许可

本仓库的独立实现和文档采用 [MIT 许可证](LICENSE)，版权归 RichardThunder 所有。分发软件副本或实质性部分时，请保留版权声明与许可声明。该许可不涵盖 Windows 原作及其素材。
