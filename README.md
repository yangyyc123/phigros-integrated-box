# Phigros集成箱

一个**离线优先**的 Phigros 玩家工具箱，支持 **Android 与 Windows** 双端（Flutter 3.50）。

## 已实现功能

* **存档解析**：导入本地存档（`com.PigeonGames.Phigros.v2.playerprefs.xml` 内容，或游戏内「导出存档」得到的字符串），纯本地解密还原全部成绩。已用官方测试向量验证解密算法。
* **存档导出 / 导入 / 备份**：把导入的存档重新加密导出为游戏本地存档 XML（可复制或保存文件），支持从文件导入；备份保存在本机应用目录，可随时恢复或删除。原版游戏本身不提供导出功能，这一项由工具箱补足。
* **自动获取存档（Android）**：原版游戏没有「导出存档」入口，工具箱可通过 Root 或 Shizuku（免 root）直接读取游戏私有目录中的本地存档，读到后自动解析导入；失败时给出手动方式指引。
* **云存档**：支持 **TapTap 扫码登录** 后直接从云端拉取存档（device-code 登录 → LeanCloud session → 下载 zip），也支持导入 `cloud.save` zip 文件；解密后解析成绩并导入。导入结果会缓存到本地，**重启应用不丢失**。
* **谱面回放渲染器**：预览谱面时渲染判定线事件（移动 / 旋转 / 透明度）、音符上下方向、speed 事件与绘制层级；支持曲绘背景、音乐同步播放与**沉浸模式**（隐藏集成箱界面，点击退出）。
* **本地谱面库**：从在线谱库下载的谱面会自动保存（谱面 JSON + 音乐 + 曲绘），可在谱面页「本地谱面库」中再次打开；渲染器使用 Phira 开源 note 素材与打击特效（GPL-3.0）。
* **社区工具导航**：内置 Phira、Re:PhiEdit Next、sim-phi、PhiZone Player、phichain、PhiStudio 等开源工具的仓库 / 发行版 / 网页版入口（2026-12 核实）。
* **评分报告**：基于存档生成 8 个维度的评分（综合实力 / 准度 / 曲池深度 / 攻坚能力 / 收歌能力 / 肝度 / 稳定性 / 细节控）与玩梗评语，可一键导出图片报告。
* **rks / B27 分析**：按 4.1.0 规则（B27 + P3）计算 rks，展示 B27 列表、φ 成绩与统计。
* **定数表**：内置 4.1.0.1 全 329 首曲目定数，支持按曲名 / 作者 / 章节搜索、难度切换与定数排序。
* **rks 计算器**：任选曲目与难度，输入 ACC 计算单曲 rks；或输入目标 rks 反算所需 ACC。
* **谱面查看**：导入谱面 JSON（兼容官方旧格式与 Phira 新格式），查看物量、BPM、时长、判定线数、音符类型统计与「时间 × 位置」分布图。
* **Phira 在线谱库**：接入 Phira 公开 API，浏览/搜索在线谱面（约 9800 张），支持类型筛选、评分排序与分页；选中谱面可直接下载 PEZ 并解析查看。
* 支持宽屏（侧边导航）与窄屏（底部导航）自适应布局，深色主题。

## 功能预览

- **概览**：一眼看到 rks、B27 前 27 名、φ / FC 统计，一键生成评分报告；手机端提示如何获取存档，桌面端提示文件导入。
- **成绩**：搜索 / 难度筛选全部成绩，支持导出加密存档、创建本地备份、自动获取存档（Android）、TapTap 扫码拉取云存档，或导入 `cloud.save` zip。
- **评分报告**：8 维度评分 + 玩梗评语，可导出 PNG 图片报告。
- **定数表**：全曲定数检索、按难度与定数排序。
- **计算器**：单曲 rks 计算、目标 rks 反算所需 ACC。
- **谱面**：在线浏览 Phira 谱库并直接解析查看，或导入本地谱面 JSON。
- **更多**：社区工具导航（游玩 / 制谱 / 转换 / 开发库），检查 GitHub 更新。

## 双端构建状态

|平台|状态|产物|
|-|-|-|
|Windows|✅ 已构建|`dist/windows/phigros\_toolbox.exe`（含 `flutter\_windows.dll` 与 `data/`，需整个目录一起分发）|
|Android|✅ 已构建|`dist/android/phigros-toolbox-release.apk`（约 50MB，debug 签名，安装时需允许未知来源）|

## 构建说明

本项目在**中文路径**（`D:\\phigros工具箱开发`）下开发。Flutter 的着色器编译器（impellerc）不支持中文路径，因此通过英文 junction 构建：

```powershell
# 一次性：创建英文构建入口
New-Item -ItemType Junction -Path D:\\pg -Target "D:\\phigros工具箱开发"

# 每次构建：加载环境（工作区内缓存、MinGit、便携 CMake、Android SDK/JDK）
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
cd D:\\pg
. .\\scripts\\flutter-env.ps1

flutter build windows --release
flutter build apk --release
```

> 注意：当前环境的 Flutter 工具需要放宽文件沙箱权限运行（它通过管道捕获 git / Gradle / CMake 子进程输出）。在普通桌面终端（无沙箱）中直接 `flutter build` 即可。

### 环境细节

* Flutter 3.50.2 位于 `.toolchain/flutter`（未提交）。
* 依赖包缓存：`.toolchain/pub-cache`；Gradle 缓存：`.toolchain/gradle-home`。
* MinGit（`.toolchain/flutter/bin/mingit`）供 Flutter 工具调用 git。
* 便携 CMake 4.5.1 位于 `.toolchain/cmake`，通过 `FLUTTER\_CMAKE\_PATH` 指定。
* 因为本机 Visual Studio 缺少 VS 自带的 CMake 组件，`flutter\_tools` 的 `visual\_studio.dart` 做了最小修改：允许 `FLUTTER\_CMAKE\_PATH` 指定独立 CMake，并省略该组件检查。

## 数据来源与致谢

本项目不包含游戏本体或版权资源，仅使用社区整理的公开数据：

|数据|来源|
|-|-|
|曲目 / 定数表（4.1.0.1，329 首）|[Catrong/phi-plugin](https://github.com/Catrong/phi-plugin) `resources/info/info.csv`|
|Phira 在线谱库|[Phira 公开 API](https://phira.5wyxi.com)（[TeamFlos/phira](https://github.com/TeamFlos/phira)）|
|社区工具导航|各项目 GitHub 仓库（见应用内「更多 → 社区工具」）|
|本地存档解密算法|[yt6983138/PhigrosLibraryCSharp](https://github.com/yt6983138/PhigrosLibraryCSharp)|
|云存档格式参考|[7aGiven/PhigrosLibrary](https://github.com/7aGiven/PhigrosLibrary)、[phigros-score-library](https://pypi.org/project/phigros-score-library/)|
|谱面格式说明|[Lchzh Docs](https://docs.lchzh.net/learning/phigros/)、[Phira 文档](https://teamflos.github.io/phira-docs/)|

### rks 规则（3.11.0 之后）

* 单曲：`rks = ((ACC − 55) / 45)² × 定数`，`ACC < 70` 时记 0。
* 个人：取单曲 rks 最高的 **27** 条成绩，加上按 rks 排序前 **3** 条 φ 成绩，求和后 **除以 30**（φ 可与 B27 重复计入）。

## 项目结构

```
lib/
  core/                 纯 Dart 核心（可独立测试）
    crypto/             本地/云存档 AES 加解密
    data/               曲目、成绩、曲库模型
    rks/                rks 计算
    save/               本地存档解析
    chart/              谱面 JSON 解析
  ui/                   界面（material\_ui）
  app\_state.dart        全局状态
  app.dart / main.dart  入口
assets/data/songdata.json  曲目定数数据
test/                   单元测试（含官方解密向量与交叉验证）
scripts/                构建环境与数据生成脚本
```

## Phira 在线谱库

* 接口：Phira 官方公开 API `https://phira.5wyxi.com/chart`（无需登录）。
* 支持：类型筛选（全部 / 已上架 / 未上架 / 特殊）、按评分排序、按曲名/谱师/作曲搜索、分页加载。
* 选中谱面后下载 PEZ（ZIP），在本地解压并解析 RPE 格式谱面 JSON，直接进入「谱面查看」。
* 在线谱面内容版权归对应谱师 / 曲师所有，工具箱仅做浏览与个人查看，不缓存、不上传、不重新分发。

## 存档导出与备份

原版 Phigros 没有存档导出/导入入口。工具箱的「导出存档」会把当前解析结果重新加密为
`com.PigeonGames.Phigros.v2.playerprefs.xml` 格式（AES-256-CBC + URL 编码），可复制或保存文件；
「备份」把原始存档文本保存在本机应用目录，可随时恢复。

* 把导出的 XML 写回游戏，需要能访问 Android 的 `Android/data/com.PigeonGames.Phigros/files/`（一般需 root、Shizuku 或文件管理器授权）。
* 备份仅保存在本机应用目录，不会上传。
* 导出的文件能否被游戏正确读取取决于游戏版本与存档完整性，操作前请先备份原文件。

## 已知限制 / 下一步

* 云存档（zip）解析与账号查分尚未接入（本地存档已覆盖主要场景）。
* 谱面查看目前是统计 + 分布图，完整判定线动画渲染待后续版本。
* 在线谱库仅接入浏览/下载查看；PEC 等旧格式谱面包暂不支持解析。
* 曲库数据随游戏版本更新，内置 4.1.0.1；可通过 `scripts/build-songdata.js` 用新的 `info.csv` 重新生成。

## AI 与人类分工声明

本项目在开发中使用了 AI 编程助手，为便于开源社区了解内容来源，特此说明：

### 人类完成

* 项目发起、需求定义与功能方向（查分 / 定数 / 计算器 / 谱面 / 在线谱库 / 存档 / 社区工具）
* 应用图标手绘（`assets/icon/app\_icon.png`）
* 功能验收与问题反馈（如安卓端运行测试、链接跳转问题）
* 发布决策与最终审核

### AI 完成

* 代码实现：Dart / Flutter 核心逻辑与界面、存档加解密、RPE 谱面解析、Phira API 对接
* 构建与环境适配：Flutter 工具链、junction、CMake、Gradle 配置
* 测试：单元测试、集成测试（含官方解密向量与往返校验）
* 文档：README、调研报告初稿、社区工具清单的核实与录入

### 说明

* AI 工具：DeepSeek 模型 + DeepSeek Harness（本地 agent 运行环境）。
* 仓库中的 git 提交由人类账户执行，但代码主体为 AI 生成。
* AI 生成内容可能存在错误或遗漏，使用者应自行审查；欢迎通过 Issue / PR 修正。

## 许可证

本项目以 **GNU General Public License v3.0（GPL-3.0）** 授权，全文见 [LICENSE](LICENSE)。

- 你可以自由使用、修改、分发本程序（包括商用），但分发衍生作品时必须同样以 **GPL-3.0** 开源，并保留版权声明
- 本程序为自由软件，不提供任何担保
- Copyright (C) 2026 yangyyc123

> 说明：选择 GPL-3.0 是为了保证「Phigros 集成箱」及其衍生版本始终对社区保持开源；若你只想在私有项目里使用，请自行评估合规性。

## 免责声明

本工具为非官方社区项目，与 Pigeon Games 无关。游戏数据版权归原权利方所有，请勿用于商业用途。

