/// 社区工具分类。
enum ToolCategory {
  play('游玩平台'),
  charting('制谱工具'),
  convert('格式转换'),
  library('开发库 / 渲染');

  const ToolCategory(this.label);

  final String label;
}

/// 一个社区开源工具条目（用于「社区工具」导航）。
class CommunityTool {
  const CommunityTool({
    required this.id,
    required this.name,
    required this.description,
    required this.repoUrl,
    required this.category,
    this.releaseUrl,
    this.webUrl,
    this.platforms = const [],
    this.latestVersion,
    this.archived = false,
  });

  final String id;
  final String name;
  final String description;
  final String repoUrl;
  final String? releaseUrl;
  final String? webUrl;
  final ToolCategory category;
  final List<String> platforms;
  final String? latestVersion;
  final bool archived;
}

/// 内置工具清单。
///
/// 数据于 2026-12 核实：仓库、最新发行版与归档状态。
/// 所有项目均为社区开源项目，与《Phigros》官方无关。
class CommunityTools {
  CommunityTools._();

  static const List<CommunityTool> all = <CommunityTool>[
    // ---------------------------------------------------------------- 游玩平台
    CommunityTool(
      id: 'phira',
      name: 'Phira',
      description: '基于 Phigros 玩法的社区音游，含在线谱库、排行榜、资源包与多人联机。',
      repoUrl: 'https://github.com/TeamFlos/phira',
      releaseUrl: 'https://github.com/TeamFlos/phira/releases',
      category: ToolCategory.play,
      platforms: ['Windows', 'Android', 'iOS', 'Linux'],
      latestVersion: 'v0.8.3',
    ),
    CommunityTool(
      id: 'phi-zone-player',
      name: 'PhiZone Player',
      description: 'HTML5 Phigros 谱面播放器，支持 RPE 的 info.txt 与 Phira 的 extra.json。',
      repoUrl: 'https://github.com/PhiZone/player',
      releaseUrl: 'https://github.com/PhiZone/player/releases',
      webUrl: 'https://player.phi.zone/',
      category: ToolCategory.play,
      platforms: ['网页', 'Windows', 'Android'],
      latestVersion: 'v0.3.0',
    ),
    CommunityTool(
      id: 'sim-phi',
      name: 'sim-phi',
      description: '用 js/canvas 还原 Phigros 画面的模拟器（核心代码由 lchzh3473 编写）。',
      repoUrl: 'https://github.com/Zcytolx/sim-phi',
      webUrl: 'https://goro.top/sim-phi/',
      category: ToolCategory.play,
      platforms: ['网页'],
    ),
    CommunityTool(
      id: 'sim-phi-electron',
      name: 'sim-phi Electron',
      description: 'lchzh3473 模拟器的 Electron 桌面移植版。',
      repoUrl: 'https://github.com/chiyuki0325/sim-phi-electron',
      releaseUrl: 'https://github.com/chiyuki0325/sim-phi-electron/releases',
      category: ToolCategory.play,
      platforms: ['Windows', 'Linux'],
      latestVersion: 'v1.4.22.b45',
    ),

    // ---------------------------------------------------------------- 制谱工具
    CommunityTool(
      id: 'rpe-next',
      name: 'Re:PhiEdit Next',
      description: '非官方制谱器：音符/判定线动画、音频分析、视频渲染、联机协作与 AI 辅助。',
      repoUrl: 'https://github.com/kclg-YSJ/rpe-next',
      releaseUrl: 'https://github.com/kclg-YSJ/rpe-next/releases',
      webUrl: 'https://kclg-ysj.github.io/rpe-next/',
      category: ToolCategory.charting,
      platforms: ['网页', 'Windows', 'macOS', 'Linux'],
      latestVersion: 'v0.14.1',
    ),
    CommunityTool(
      id: 'phichain',
      name: 'phichain',
      description: '基于 Rust + Bevy 的 Phigros 制谱工具链。',
      repoUrl: 'https://github.com/Ivan-1F/phichain',
      releaseUrl: 'https://github.com/Ivan-1F/phichain/releases',
      category: ToolCategory.charting,
      platforms: ['Windows', 'macOS', 'Linux'],
      latestVersion: 'v0.5.0',
    ),
    CommunityTool(
      id: 'kipphi',
      name: 'Kipphi Apparatus',
      description: '轻量、高性能、跨平台的 Phigros 制谱器，兼容 RPE JSON。',
      repoUrl: 'https://github.com/TeamZincs/kipphi-apparatus',
      releaseUrl: 'https://github.com/TeamZincs/kipphi-apparatus/releases',
      category: ToolCategory.charting,
      platforms: ['Windows', 'macOS'],
      latestVersion: 'v2.2.0-beta.2',
    ),
    CommunityTool(
      id: 'phi-studio',
      name: 'PhiStudio',
      description: '安卓原生 RPE 谱面编辑器（该项目已归档，后继为 PhiStudio-Rust）。',
      repoUrl: 'https://github.com/BigCamper68/PhiStudio',
      releaseUrl: 'https://github.com/BigCamper68/PhiStudio/releases',
      category: ToolCategory.charting,
      platforms: ['Android'],
      latestVersion: 'v1.0.9',
      archived: true,
    ),

    // ---------------------------------------------------------------- 格式转换
    CommunityTool(
      id: 'chart-transformer',
      name: 'PhigrosChartTransformer',
      description: '将 Phigros 官方谱面转换为 Phira 的 PEZ 格式（个人练习用途）。',
      repoUrl: 'https://github.com/zwtwz/PhigrosChartTransformer',
      releaseUrl: 'https://github.com/zwtwz/PhigrosChartTransformer/releases',
      category: ToolCategory.convert,
      platforms: ['Windows'],
      latestVersion: 'v0.1.1',
    ),
    CommunityTool(
      id: 'phi-chart-transform',
      name: 'Phi_Chart_Transform',
      description: 'Phigros 官谱 JSON 转换为制谱器格式的转谱工具。',
      repoUrl: 'https://github.com/Anslate/Phi_Chart_Transform',
      category: ToolCategory.convert,
      platforms: [],
    ),

    // ---------------------------------------------------------------- 开发库 / 渲染
    CommunityTool(
      id: 'phigros-library-csharp',
      name: 'PhigrosLibraryCSharp',
      description: '社区维护的 C# 存档解析库（本项目存档解密算法的参考实现）。',
      repoUrl: 'https://github.com/yt6983138/PhigrosLibraryCSharp',
      category: ToolCategory.library,
      platforms: ['跨平台'],
    ),
    CommunityTool(
      id: 'phigros-library-python',
      name: 'PhigrosLibrary (Python)',
      description: 'Phigros 云存档解析与序列化、B19/RKS 计算、TapTap 登录。',
      repoUrl: 'https://github.com/BL-BlueLighting/PhigrosLibrary-CSharp',
      category: ToolCategory.library,
      platforms: ['跨平台'],
    ),
    CommunityTool(
      id: 'phi-chart-render',
      name: 'PhiChartRender',
      description: 'Phigros 谱面在线渲染/播放器（phi-chart-render 的增强版）。',
      repoUrl: 'https://github.com/187J3X1-114514/PhiChartRender',
      releaseUrl: 'https://github.com/187J3X1-114514/PhiChartRender/releases',
      category: ToolCategory.library,
      platforms: ['Windows', '网页'],
    ),
  ];

  static List<CommunityTool> of(ToolCategory category) =>
      all.where((tool) => tool.category == category).toList(growable: false);
}
