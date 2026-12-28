import 'package:flutter/scheduler.dart';
import 'package:pure_live/common/index.dart';
import 'package:google_fonts/google_fonts.dart';

class MyTheme {
  final Color? primaryColor;
  final ColorScheme? colorScheme;

  MyTheme({this.primaryColor, this.colorScheme}) : assert(colorScheme == null || primaryColor == null);

  /// Web 端中文字体加载状态：加载完成后需要重算主题（MyApp 监听它并调用 [applyTheme]）。
  static final loaded = false.obs;

  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;

  // ---------------------------------------------------------------------------
  // 主题缓存
  //
  // ThemeData 的构建（ColorScheme.fromSeed、TextTheme、各子主题）不便宜；以前
  // main.dart 的 Obx 里任何设置变化都会把明/暗两套 ThemeData 重算一遍。这里按
  // 「影响主题的全部输入」做缓存：输入不变直接返回同一个 ThemeData 实例
  // （MaterialApp / AnimatedTheme 走 identical 快速路径），只有真正改了颜色、
  // 字体或字号才重新构建。
  // ---------------------------------------------------------------------------

  static ThemeData? _lightCache;
  static String? _lightCacheKey;
  static ThemeData? _darkCache;
  static String? _darkCacheKey;

  /// 壁纸占据画布时页面 scaffold 底色需要透明（由 MyApp 监听 BackgroundController 维护）。
  static bool wallpaperActive = false;

  /// 系统动态取色（Material You）当前拿到的明/暗配色，由 MyApp 的 DynamicColorBuilder 更新。
  static ColorScheme? _dynamicLight;
  static ColorScheme? _dynamicDark;

  /// 最近一次推送给 GetMaterialApp 的主题与模式，用于幂等判断，避免重复触发 GetRoot 重建。
  static ThemeData? _appliedLight;
  static ThemeData? _appliedDark;
  static ThemeMode? _appliedMode;

  static final Expando<ThemeData> _transparentScaffoldCache = Expando<ThemeData>();

  ThemeData get lightThemeData => _cachedTheme(Brightness.light);
  ThemeData get darkThemeData => _cachedTheme(Brightness.dark);

  ThemeData _cachedTheme(Brightness brightness) {
    final font = SettingsService.to.font;
    final fontFamily = _resolveFontFamily(
      font.fontFamilyName.v,
      font.fontList.map((e) => e.id).toList(),
    );
    final fontSizeBodySmall = font.fontSizeBodySmall.v;
    final fontSizeBodyMedium = font.fontSizeBodyMedium.v;
    final fontSizeBodyLarge = font.fontSizeBodyLarge.v;
    final fontSizeTitleMedium = font.fontSizeTitleMedium.v;
    final fontSizeTitleLarge = font.fontSizeTitleLarge.v;

    final key = [
      brightness == Brightness.dark ? 'd' : 'l',
      primaryColor?.toARGB32() ?? 0,
      colorScheme?.hashCode ?? 0,
      fontFamily ?? '',
      fontSizeBodySmall,
      fontSizeBodyMedium,
      fontSizeBodyLarge,
      fontSizeTitleMedium,
      fontSizeTitleLarge,
    ].join('|');

    if (brightness == Brightness.light) {
      if (_lightCache != null && _lightCacheKey == key) return _lightCache!;
    } else {
      if (_darkCache != null && _darkCacheKey == key) return _darkCache!;
    }

    final theme = _buildTheme(
      brightness,
      fontFamily: fontFamily,
      fontSizeBodySmall: fontSizeBodySmall,
      fontSizeBodyMedium: fontSizeBodyMedium,
      fontSizeBodyLarge: fontSizeBodyLarge,
      fontSizeTitleMedium: fontSizeTitleMedium,
      fontSizeTitleLarge: fontSizeTitleLarge,
    );

    if (brightness == Brightness.light) {
      _lightCache = theme;
      _lightCacheKey = key;
    } else {
      _darkCache = theme;
      _darkCacheKey = key;
    }
    return theme;
  }

  /// 壁纸占据画布时的透明 scaffold 主题副本（按 base 实例缓存，只 copy 一次）。
  static ThemeData transparentScaffold(ThemeData base) {
    return _transparentScaffoldCache[base] ??= base.copyWith(scaffoldBackgroundColor: Colors.transparent);
  }

  /// 更新系统动态取色结果（MyApp 的 DynamicColorBuilder 回调里调用）。
  static void setDynamicSchemes(ColorScheme? light, ColorScheme? dark) {
    _dynamicLight = light;
    _dynamicDark = dark;
  }

  /// 按当前设置计算明/暗两套主题（命中缓存时返回同一实例）。
  static (ThemeData light, ThemeData dark) computeThemes() {
    final themeSettings = SettingsService.to.theme;
    final useDynamic = themeSettings.enableDynamicTheme.v && _dynamicLight != null && _dynamicDark != null;

    ThemeData lightBase;
    ThemeData darkBase;
    if (useDynamic) {
      lightBase = MyTheme(colorScheme: _dynamicLight!.harmonized()).lightThemeData;
      darkBase = MyTheme(colorScheme: _dynamicDark!.harmonized()).darkThemeData;
    } else {
      final color = HexColor(themeSettings.themeColorSwitch.v);
      lightBase = MyTheme(primaryColor: color).lightThemeData;
      darkBase = MyTheme(primaryColor: color).darkThemeData;
    }
    if (wallpaperActive) {
      lightBase = transparentScaffold(lightBase);
      darkBase = transparentScaffold(darkBase);
    }
    return (lightBase, darkBase);
  }

  /// 首帧构建 GetMaterialApp 后记录已经生效的主题，避免随后重复触发 changeTheme。
  static void seedApplied(ThemeData light, ThemeData dark, ThemeMode mode) {
    _appliedLight = light;
    _appliedDark = dark;
    _appliedMode = mode;
  }

  /// 把当前设置对应的主题推送给 GetMaterialApp。
  ///
  /// 只在主题实例或模式真正变化时才调用 Get.changeTheme / changeThemeMode，
  /// 重复调用（多个设置同时变化、监听器与显式调用叠加）不会引起多余重建。
  static void applyTheme() {
    // GetRoot 尚未挂载（启动早期）时跳过，首帧会按当前设置直接构建主题。
    try {
      if (Get.context == null) return;
    } catch (_) {
      return;
    }
    // 构建/布局阶段不能触发 Get.changeTheme（会 markNeedsBuild），推迟到帧后。
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => applyTheme());
      return;
    }
    final (light, dark) = computeThemes();
    if (!identical(_appliedLight, light)) {
      _appliedLight = light;
      Get.changeTheme(light);
    }
    if (!identical(_appliedDark, dark)) {
      _appliedDark = dark;
      Get.changeTheme(dark);
    }
    final mode = SettingsService.to.theme.themeMode;
    if (_appliedMode != mode) {
      _appliedMode = mode;
      Get.changeThemeMode(mode);
    }
  }

  String? _resolveFontFamily(String selectedName, List<String> customFonts) {
    if (customFonts.contains(selectedName)) {
      return selectedName;
    }
    // Web 端：canvaskit 不读系统字体，Google Fonts CDN（fonts.gstatic.com）又
    // 无法访问，中文会渲染成方框。启动时从 web/fonts/ 动态加载内置苹方字体
    // （见 main.dart _loadWebFont，字体只进 Web 产物、不占 APK 体积）。
    if (PlatformUtils.isWeb) {
      return MyTheme.loaded.v ? 'WebSansSC' : null;
    }
    // Android 默认 Roboto（系统自带），中文自动回退系统字体（如 MIUI 的 MiSans）。
    if (PlatformUtils.isAndroid) {
      return GoogleFonts.roboto().fontFamily;
    }
    return null;
  }

  TextTheme _buildTextTheme({
    required TextTheme base,
    required String? fontFamily,
    required double fontSizeBodySmall,
    required double fontSizeBodyMedium,
    required double fontSizeBodyLarge,
    required double fontSizeTitleMedium,
    required double fontSizeTitleLarge,
  }) {
    final localized = fontFamily != null ? base.apply(fontFamily: fontFamily) : base;

    TextStyle scale(TextStyle? style, double target) {
      return (style ?? const TextStyle()).copyWith(fontSize: target);
    }

    return localized.copyWith(
      displayLarge: scale(localized.displayLarge, fontSizeBodySmall * 4.75),
      displayMedium: scale(localized.displayMedium, fontSizeBodySmall * 3.75),
      displaySmall: scale(localized.displaySmall, fontSizeBodySmall * 3.0),

      headlineLarge: scale(localized.headlineLarge, fontSizeTitleLarge * 1.6),
      headlineMedium: scale(localized.headlineMedium, fontSizeTitleLarge * 1.4),
      headlineSmall: scale(localized.headlineSmall, fontSizeTitleLarge * 1.2),

      titleLarge: scale(localized.titleLarge, fontSizeTitleLarge).copyWith(fontWeight: semiBold),
      titleMedium: scale(localized.titleMedium, fontSizeTitleMedium).copyWith(fontWeight: medium),
      titleSmall: scale(localized.titleSmall, fontSizeBodyLarge).copyWith(fontWeight: medium),

      bodyLarge: scale(localized.bodyLarge, fontSizeBodyLarge),
      bodyMedium: scale(localized.bodyMedium, fontSizeBodyMedium),
      bodySmall: scale(localized.bodySmall, fontSizeBodySmall),

      labelLarge: scale(localized.labelLarge, fontSizeBodyMedium).copyWith(fontWeight: medium),
      labelMedium: scale(localized.labelMedium, fontSizeBodySmall),
      labelSmall: scale(localized.labelSmall, fontSizeBodySmall - 1),
    );
  }

  ThemeData _buildTheme(
    Brightness brightness, {
    required String? fontFamily,
    required double fontSizeBodySmall,
    required double fontSizeBodyMedium,
    required double fontSizeBodyLarge,
    required double fontSizeTitleMedium,
    required double fontSizeTitleLarge,
  }) {
    final bool isDark = brightness == Brightness.dark;

    ColorScheme? scheme = colorScheme;
    if (isDark && scheme != null) {
      scheme = scheme.copyWith(error: const Color(0xFFFF6347));
    }

    final baseTextTheme = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final textTheme = _buildTextTheme(
      base: baseTextTheme,
      fontFamily: fontFamily,
      fontSizeBodySmall: fontSizeBodySmall,
      fontSizeBodyMedium: fontSizeBodyMedium,
      fontSizeBodyLarge: fontSizeBodyLarge,
      fontSizeTitleMedium: fontSizeTitleMedium,
      fontSizeTitleLarge: fontSizeTitleLarge,
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorSchemeSeed: primaryColor,
      colorScheme: scheme,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
    );

    return baseTheme.copyWith(
      splashFactory: NoSplash.splashFactory,
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        tabAlignment: TabAlignment.center,
        labelStyle: textTheme.titleMedium?.copyWith(fontWeight: semiBold),
        unselectedLabelStyle: textTheme.titleMedium?.copyWith(fontWeight: regular),
        labelColor: baseTheme.colorScheme.primary,
        unselectedLabelColor: baseTheme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: semiBold),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: medium),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: textTheme.bodyLarge?.copyWith(fontWeight: medium),
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(color: baseTheme.colorScheme.onSurfaceVariant),
        leadingAndTrailingTextStyle: textTheme.labelMedium,
        selectedColor: baseTheme.colorScheme.primary,
        selectedTileColor: baseTheme.colorScheme.primary.withValues(alpha: 0.06),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: baseTheme.colorScheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        labelStyle: textTheme.bodyMedium,
        hintStyle: textTheme.bodyMedium?.copyWith(color: baseTheme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: baseTheme.colorScheme.primary, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        showDragHandle: true,
        backgroundColor: baseTheme.colorScheme.surfaceContainer,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: baseTheme.colorScheme.surfaceContainerHigh,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontWeight: semiBold),
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      // 全局统一覆盖（原先在 main.dart 每次 build 里 copyWith，现随主题一起缓存）
      appBarTheme: const AppBarTheme(surfaceTintColor: Colors.transparent),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
