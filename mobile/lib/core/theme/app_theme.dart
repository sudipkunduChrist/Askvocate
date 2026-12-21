import 'package:material_ui/material_ui.dart';

/// Raw brand palette. Screens must never read these directly — use
/// `Theme.of(context).colorScheme`, `context.semantic` or the theme's
/// component styles so light and dark mode stay in sync.
abstract final class AppColors {
  // ── Light theme — Lavender + Indigo (final) ─────────────────────────
  static const lavenderBg = Color(0xFFF5F2FF);
  static const white = Color(0xFFFFFFFF);
  static const selectedCardLight = Color(0xFFE9E5FF);
  static const indigoPrimary = Color(0xFF6554D9);
  static const indigoSoft = Color(0xFFE9E5FF);
  static const lavenderSecondary = Color(0xFF9B8CF5);
  static const lavenderSoft = Color(0xFFEEEBFF);
  static const lavenderDeep = Color(0xFF2E2466);
  static const ink = Color(0xFF17143A);
  static const inkMuted = Color(0xFF686486);
  static const inkSubtle = Color(0xFF9592AD);
  static const surfaceLow = Color(0xFFFAF8FF);
  static const surfaceMid = Color(0xFFF1EDFF);
  static const surfaceHigh = Color(0xFFEAE5FB);
  static const border = Color(0xFFDDD8F5);
  static const borderSoft = Color(0xFFE9E5FA);
  static const waveLightA = Color(0xFFDBD5FD);
  static const waveLightB = Color(0xFFE3DDFD);

  // Accent — amber stays as a highlight accent (stars, lawyer icon tile)
  static const amber = Color(0xFFEDA312);
  static const amberSoft = Color(0xFFFDF4E3);
  static const amberDeep = Color(0xFF6B4200);

  // Light semantic
  static const success = Color(0xFF0E9F6E);
  static const successSoft = Color(0xFFE8F7EF);
  static const successDeep = Color(0xFF065F46);
  static const warning = Color(0xFFC47A0A);
  static const warningSoft = Color(0xFFFEF1D6);
  static const warningDeep = Color(0xFF6B4200);
  static const danger = Color(0xFFD6334C);
  static const dangerSoft = Color(0xFFFDE5EA);
  static const dangerDeep = Color(0xFF8F1127);
  static const info = Color(0xFF4F6AE8);
  static const infoSoft = Color(0xFFE7EAFF);
  static const infoDeep = Color(0xFF232B7A);

  // ── Dark theme — Navy + Blue (final) ────────────────────────────────
  static const nightCanvas = Color(0xFF0B1220);
  static const nightSurface = Color(0xFF17243A);
  static const nightSelectedCard = Color(0xFF1C315B);
  static const nightPrimary = Color(0xFF4169F5);
  static const nightSecondary = Color(0xFF38BDF8);
  static const nightSurfaceLow = Color(0xFF0F1829);
  static const nightSurfaceMid = Color(0xFF15223A);
  static const nightSurfaceHigh = Color(0xFF1D2C47);
  static const nightBorder = Color(0xFF2B3850);
  static const nightBorderSoft = Color(0xFF202C42);
  static const nightText = Color(0xFFF8FAFC);
  static const nightTextMuted = Color(0xFFA5B2C7);
  static const nightTextSubtle = Color(0xFF7687A1);
  static const nightSecondaryContainer = Color(0xFF113B57);
  static const nightSecondaryDeep = Color(0xFFD7F2FF);
  static const nightAmber = Color(0xFFF2CA50);
  static const nightAmberContainer = Color(0xFF3A3222);
  static const nightDanger = Color(0xFFF28B82);
  static const nightDangerContainer = Color(0xFF4A1512);
  static const nightWaveA = Color(0xFF0E2252);
  static const nightWaveB = Color(0xFF0C2050);
  static const nightActionTop = Color(0xFF4C7BFA);
  static const nightActionBottom = Color(0xFF2A5BEC);
  static const nightInfoContainer = Color(0xFF1E3A6B);
  static const nightOnInfoContainer = Color(0xFFDCE8FF);
}

/// Spacing scale — use these everywhere instead of magic numbers.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Standard horizontal padding for screen content.
  static const double screen = 20;
}

/// Corner-radius scale.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 999;
}

/// Shared control sizes.
abstract final class AppSizes {
  static const double buttonHeight = 52;
  static const double inputHeight = 56;
  static const double minTapTarget = 48;
  static const double iconSm = 18;
  static const double iconMd = 22;
  static const double iconLg = 28;
}

/// Status colours that Material's ColorScheme has no role for
/// (success / warning / info). Available via `context.semantic`.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.accent,
    required this.onAccent,
    required this.accentContainer,
    required this.onAccentContainer,
    required this.heroSurface,
    required this.onHeroSurface,
    required this.waveA,
    required this.waveB,
    required this.actionGradientTop,
    required this.actionGradientBottom,
  });

  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color info;
  final Color infoContainer;
  final Color onInfoContainer;

  /// Amber brand accent — only for non-interactive highlights such as rating
  /// stars, AI sparkles and hint pills. Never used as a button fill.
  final Color accent;
  final Color onAccent;
  final Color accentContainer;
  final Color onAccentContainer;

  /// Brand surface for hero banners and primary callouts. Deep navy in light
  /// mode, a softer navy panel in dark mode so it never glares.
  final Color heroSurface;
  final Color onHeroSurface;

  /// Organic wave accents drawn behind dark-mode screens. Transparent in
  /// light mode.
  final Color waveA;
  final Color waveB;

  /// Vertical gradient for the primary action button. Identical colours in
  /// light mode (solid indigo); a lighter-to-deeper blue in dark mode.
  final Color actionGradientTop;
  final Color actionGradientBottom;

  static const light = AppSemanticColors(
    success: AppColors.success,
    successContainer: AppColors.successSoft,
    onSuccessContainer: AppColors.successDeep,
    warning: AppColors.warning,
    warningContainer: AppColors.warningSoft,
    onWarningContainer: AppColors.warningDeep,
    info: AppColors.info,
    infoContainer: AppColors.infoSoft,
    onInfoContainer: AppColors.infoDeep,
    accent: AppColors.amber,
    onAccent: AppColors.ink,
    accentContainer: AppColors.amberSoft,
    onAccentContainer: AppColors.amberDeep,
    heroSurface: AppColors.indigoPrimary,
    onHeroSurface: AppColors.white,
    waveA: AppColors.waveLightA,
    waveB: AppColors.waveLightB,
    actionGradientTop: AppColors.indigoPrimary,
    actionGradientBottom: AppColors.indigoPrimary,
  );

  static const dark = AppSemanticColors(
    success: Color(0xFF4ADE80),
    successContainer: Color(0xFF0F3D2A),
    onSuccessContainer: Color(0xFFB8F5D2),
    warning: Color(0xFFFBBF24),
    warningContainer: Color(0xFF4A3606),
    onWarningContainer: Color(0xFFFDE68A),
    info: Color(0xFF93C5FD),
    infoContainer: AppColors.nightInfoContainer,
    onInfoContainer: AppColors.nightOnInfoContainer,
    accent: AppColors.nightAmber,
    onAccent: Color(0xFF241A00),
    accentContainer: AppColors.nightAmberContainer,
    onAccentContainer: Color(0xFFF6D89A),
    heroSurface: AppColors.nightSelectedCard,
    onHeroSurface: AppColors.nightText,
    waveA: AppColors.nightWaveA,
    waveB: AppColors.nightWaveB,
    actionGradientTop: AppColors.nightActionTop,
    actionGradientBottom: AppColors.nightActionBottom,
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? accent,
    Color? onAccent,
    Color? accentContainer,
    Color? onAccentContainer,
    Color? heroSurface,
    Color? onHeroSurface,
    Color? waveA,
    Color? waveB,
    Color? actionGradientTop,
    Color? actionGradientBottom,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentContainer: accentContainer ?? this.accentContainer,
      onAccentContainer: onAccentContainer ?? this.onAccentContainer,
      heroSurface: heroSurface ?? this.heroSurface,
      onHeroSurface: onHeroSurface ?? this.onHeroSurface,
      waveA: waveA ?? this.waveA,
      waveB: waveB ?? this.waveB,
      actionGradientTop: actionGradientTop ?? this.actionGradientTop,
      actionGradientBottom: actionGradientBottom ?? this.actionGradientBottom,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t)!,
      onAccentContainer: Color.lerp(
        onAccentContainer,
        other.onAccentContainer,
        t,
      )!,
      heroSurface: Color.lerp(heroSurface, other.heroSurface, t)!,
      onHeroSurface: Color.lerp(onHeroSurface, other.onHeroSurface, t)!,
      waveA: Color.lerp(waveA, other.waveA, t)!,
      waveB: Color.lerp(waveB, other.waveB, t)!,
      actionGradientTop: Color.lerp(
        actionGradientTop,
        other.actionGradientTop,
        t,
      )!,
      actionGradientBottom: Color.lerp(
        actionGradientBottom,
        other.actionGradientBottom,
        t,
      )!,
    );
  }
}

/// Single source of truth for Askvocate's visual language.
abstract final class AppTheme {
  static const fontFamily = 'PlusJakartaSans';

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.indigoPrimary,
    onPrimary: AppColors.white,
    primaryContainer: AppColors.selectedCardLight,
    onPrimaryContainer: AppColors.ink,
    secondary: AppColors.lavenderSecondary,
    onSecondary: AppColors.white,
    secondaryContainer: AppColors.lavenderSoft,
    onSecondaryContainer: AppColors.lavenderDeep,
    tertiary: AppColors.success,
    onTertiary: AppColors.white,
    tertiaryContainer: AppColors.successSoft,
    onTertiaryContainer: AppColors.successDeep,
    error: AppColors.danger,
    onError: AppColors.white,
    errorContainer: AppColors.dangerSoft,
    onErrorContainer: AppColors.dangerDeep,
    surface: AppColors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkMuted,
    surfaceContainerLowest: AppColors.lavenderBg,
    surfaceContainerLow: AppColors.surfaceLow,
    surfaceContainer: AppColors.surfaceMid,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainerHighest: AppColors.surfaceHigh,
    outline: AppColors.border,
    outlineVariant: AppColors.borderSoft,
    inverseSurface: AppColors.ink,
    onInverseSurface: AppColors.white,
    inversePrimary: AppColors.lavenderSecondary,
    shadow: AppColors.lavenderDeep,
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.nightPrimary,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: AppColors.nightSelectedCard,
    onPrimaryContainer: AppColors.nightText,
    secondary: AppColors.nightSecondary,
    onSecondary: Color(0xFF062033),
    secondaryContainer: AppColors.nightSecondaryContainer,
    onSecondaryContainer: AppColors.nightSecondaryDeep,
    tertiary: Color(0xFF5FD3A5),
    onTertiary: Color(0xFF003824),
    tertiaryContainer: Color(0xFF0B4A36),
    onTertiaryContainer: Color(0xFFB5F2D9),
    error: AppColors.nightDanger,
    onError: Color(0xFF3B0907),
    errorContainer: AppColors.nightDangerContainer,
    onErrorContainer: Color(0xFFFFDAD6),
    surface: AppColors.nightSurface,
    onSurface: AppColors.nightText,
    onSurfaceVariant: AppColors.nightTextMuted,
    surfaceContainerLowest: AppColors.nightCanvas,
    surfaceContainerLow: AppColors.nightSurfaceLow,
    surfaceContainer: AppColors.nightSurfaceMid,
    surfaceContainerHigh: AppColors.nightSurfaceHigh,
    surfaceContainerHighest: AppColors.nightSurfaceHigh,
    outline: AppColors.nightBorder,
    outlineVariant: AppColors.nightBorderSoft,
    inverseSurface: AppColors.nightText,
    onInverseSurface: AppColors.nightCanvas,
    inversePrimary: AppColors.nightPrimary,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static ThemeData get light => _build(_lightScheme, AppSemanticColors.light);
  static ThemeData get dark => _build(_darkScheme, AppSemanticColors.dark);

  static ThemeData _build(ColorScheme scheme, AppSemanticColors semantic) {
    final textTheme = _textTheme();
    final border12 = BorderRadius.circular(AppRadius.md);
    final border16 = BorderRadius.circular(AppRadius.lg);

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      splashFactory: InkSparkle.splashFactory,
      extensions: [semantic],

      appBarTheme: AppBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        iconTheme: IconThemeData(
          color: scheme.onSurface,
          size: AppSizes.iconMd,
        ),
      ),

      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: border16,
          side: BorderSide(color: scheme.outline),
        ),
      ),

      // Actions use the primary brand colour (Indigo #6554D9 in light,
      // Blue #4169F5 in dark) with white labels.
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(64, AppSizes.buttonHeight),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.12);
            }
            return scheme.primary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            return scheme.onPrimary;
          }),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
            ),
          ),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(64, AppSizes.buttonHeight),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            return scheme.primary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BorderSide(
                color: scheme.primary.withValues(alpha: 0.45),
                width: 1.5,
              );
            }
            return BorderSide(color: scheme.primary, width: 1.5);
          }),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
            ),
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(48, AppSizes.minTapTarget),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            return scheme.primary;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surface,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle: textTheme.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        floatingLabelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.primary,
        ),
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: border12,
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        elevation: 2,
        insetPadding: const EdgeInsets.all(AppSpacing.lg),
        shape: RoundedRectangleBorder(borderRadius: border12),
      ),

      dividerTheme: DividerThemeData(
        color: scheme.outline,
        thickness: 1,
        space: 1,
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primaryContainer,
        linearMinHeight: 6,
        refreshBackgroundColor: scheme.surface,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppSizes.iconMd,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: border12),
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
      ),
    );
  }

  static TextTheme _textTheme() {
    const family = fontFamily;
    return const TextTheme(
      displayLarge: TextStyle(
        fontFamily: family,
        fontSize: 36,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      displayMedium: TextStyle(
        fontFamily: family,
        fontSize: 32,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      displaySmall: TextStyle(
        fontFamily: family,
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineLarge: TextStyle(
        fontFamily: family,
        fontSize: 26,
        height: 1.24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontFamily: family,
        fontSize: 24,
        height: 1.26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      headlineSmall: TextStyle(
        fontFamily: family,
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      titleLarge: TextStyle(
        fontFamily: family,
        fontSize: 18,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: TextStyle(
        fontFamily: family,
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        fontFamily: family,
        fontSize: 14,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        fontFamily: family,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        fontFamily: family,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        fontFamily: family,
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        fontFamily: family,
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        fontFamily: family,
        fontSize: 13,
        height: 1.25,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: TextStyle(
        fontFamily: family,
        fontSize: 11,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
    );
  }
}

/// Shorthand accessors so screens never reach into raw colours.
extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppSemanticColors get semantic =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
