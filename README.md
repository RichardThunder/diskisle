# SpaceSniffer for macOS

基于 Windows 版公开交互设计独立开发的 macOS 磁盘空间分析器。中文界面，支持浅色和深色外观，要求 macOS 14 或更高版本。与 Uderzo Software 无隶属关系。

## 下载安装

[查看最新版本](https://github.com/RichardThunder/space_sniffer4mac/releases/latest) · macOS 14+ · Apple Silicon 和 Intel 通用

| 下载 | 安装方式 |
| --- | --- |
| [DMG 磁盘镜像](https://github.com/RichardThunder/space_sniffer4mac/releases/latest/download/SpaceSniffer-macOS.dmg) | 打开镜像，把 SpaceSniffer 拖入 Applications |
| [PKG 安装包](https://github.com/RichardThunder/space_sniffer4mac/releases/latest/download/SpaceSniffer-macOS.pkg) | 双击后按系统安装向导安装到「应用程序」 |
| [ZIP 压缩包](https://github.com/RichardThunder/space_sniffer4mac/releases/latest/download/SpaceSniffer-macOS.zip) | 解压后将应用复制到「应用程序」 |

应用使用本地 ad hoc 签名，PKG 未签名，发布包未经 Apple 公证。macOS 可能会阻止首次打开。可以对照 [SHA-256 校验文件](https://github.com/RichardThunder/space_sniffer4mac/releases/latest/download/SHA256SUMS.txt) 核对下载内容，或按下方步骤从源码构建。

## 使用

1. 选择磁盘、常用位置或把一个文件夹拖入窗口。按 ⌘O 可打开系统选择器，在选择器中用 ⇧⌘G 输入路径。
2. 矩形面积表示当前统计方式下的占用，父目录内嵌子项。单击选择并局部展开，双击进入目录。双击文件在访达中定位。悬停查看路径和大小。
3. 单击斜纹块查看该目录的完整列表。零字节文件和空目录不占面积，但会出现在列表和 CSV 里。右栏可查看文件大小、修改日期和子项排名。
4. 右键或用详情栏给文件与目录添加临时颜色标记。后代继承标记用于筛选。切换扫描位置或关闭窗口会清空标记，不写入访达标签。
5. 显示选项可切换按目录、按文件类型或经典文件夹与文件配色，也可开启「内容变化时自动重扫」。检测到变化时默认只提示刷新。开启自动重扫后会合并短时间内的事件，再扫描整个所选位置。

| 快捷键 | 功能 |
| --- | --- |
| ⌘N / ⌘O / ⌥⌘O | 新窗口、选择文件夹、返回起始页 |
| ⌘R | 重扫或停止。停止后保留已统计结果 |
| ⌘[ / ⌘] / ⌘↑ / ⇧⌘↑ | 后退、前进、上一级、扫描根目录 |
| ⌘− / ⌘+ | 调整树图展开层级，范围为 1 到 8 |
| ⌘F / ⌘L / ⌘I | 筛选、切换列表与树图、切换详情栏 |
| 1–4 / 0 | 树图有焦点时，给悬停或所选项目标色、清除单项标色 |
| ⌘E | 将当前目录下符合筛选的结果导出为 UTF-8 CSV，包含绝对路径 |
| ⌘? | 使用指南 |

### 筛选

边输入边筛选，使用缓存的扫描结果。用分号分隔条件，文件名和颜色的正向匹配取并集，再与目录、大小、时间及排除条件组合。文件大小支持十进制 KB、MB、GB、TB 和二进制 KiB、MiB、GiB、TiB，默认按磁盘占用比较。时间按修改日期计算，一个月按 30 天、年按 365 天计算。

| 输入 | 结果 |
| --- | --- |
| `report` | 名称包含 report 的文件及同名匹配目录中的文件 |
| `*.jpg;*.heic;>5mb` | 超过 5 MB 的两类图片 |
| `*.mov;>6months;|draft*` | 超过半年未更新的 MOV，排除以 draft 开头的文件 |
| `\Downloads;>=1gb` | 名称匹配 Downloads 的目录下至少 1 GB 的文件 |
| `:red`、`:yellow`、`:green`、`:blue` | 匹配对应标记及其后代 |
| `|:all` | 排除所有已标记项及其后代 |

### 统计范围和权限

- 仅遍历元数据，包含隐藏文件和应用包内部目录。不读取文件内容，不提供直接删除操作。CSV 仅在选定导出位置后写入。
- 默认磁盘占用取 `st_blocks × 512`，文件大小取 `st_size`。稀疏、压缩文件或云端占位文件可能有显著差异。目录显示所含普通文件之和，不计目录自身元数据。
- 不跟随子目录中的符号链接，特殊文件和其他卷的挂载点会跳过。硬链接按设备与 inode 在一次扫描内去重，计在首先遍历到的路径下。扫描启动盘时通过正常路径访问系统卷与数据卷，排除重复挂载入口 `/System/Volumes` 与 `/Volumes`。
- 整卷概览按系统返回的容量与可用空间展示。APFS 克隆共享数据块、快照、系统开销及受保护目录会造成差额。文件占用合计不等于删除后一定能释放的空间。
- 未授权位置可能触发系统提示。点底部警告查看前 100 条错误。如需分析受保护目录，可自行在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中授权此应用，重启后重新扫描。应用不会自动提权。
- 网络卷的变化通知受文件系统支持情况影响，可以手动重扫。自动重扫默认关闭，频繁写入的大目录建议保留此设置。

## 构建和测试

使用已安装的 Xcode 工具链，无第三方依赖。可用 Xcode 打开 `Package.swift`。本地验证使用 Xcode 27.3 与 Swift 6.4.4。

```sh
swift test
./Scripts/build-app.sh
open dist/SpaceSniffer.app
```

运行 `./Scripts/package-release.sh` 可在 `dist/` 生成 DMG、PKG、ZIP 和校验文件。

也可直接指定目录启动一个新进程。

```sh
open -n dist/SpaceSniffer.app --args --scan "$PWD/Sources"
```

## 实现和参考

Windows 版公开资料描述了按面积嵌套的树图、扫描中导航、分层展开、组合筛选与临时标记。参考了 [Uderzo 产品说明](https://www.uderzo.it/main_products/space_sniffer/)、[功能介绍](https://www.uderzo.it/main_products/space_sniffer/features.html)、[操作技巧](https://www.uderzo.it/main_products/space_sniffer/tips_and_tricks.html) 与 [Windows 版使用手册](https://static.nebula-soft.com/CSEC-TOOL/Windows/SpaceSniffer/2.0.3.12/SpaceSniffer%20User%20Manual.pdf)。未找到可供移植的原版源码。以下实现基于公开行为独立设计。

| 模块 | 设计 |
| --- | --- |
| `Sources/DiskWalk` | C 封装 Darwin 的物理目录遍历，读取文件元数据及错误 |
| `Sources/DiskCore` | 后台扫描时复用已完成的不可变子树，周期性发布快照。筛选保留祖先并重新汇总。矩形布局按面积降序使用 Squarified Treemap 算法 |
| `Sources/SpaceSniffer` | SwiftUI 负责窗口、导航和列表，AppKit 负责绘图与鼠标命中测试。文件变化由 FSEvents 提示，过时任务的结果会被丢弃 |
| `Tests` | 用临时目录覆盖硬链接、符号链接、隐藏文件、稀疏文件、取消、筛选、布局、CSV 转义及窗口会话状态 |

每个窗口独立扫描。当前版本没有 Windows 的 NTFS 备用数据流、跨窗口共享扫描缓存、原版快照格式或自定义导出脚本。
