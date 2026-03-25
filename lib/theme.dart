import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  static const Color seed = Color(0xFF0A305F);
  static const Color accent = Color(0xFF1E88E5);
  static const Color accentSecondary = Color(0xFF0EA5A4);
  static const Color accentTertiary = Color(0xFF7C5CFF);
  static const Color success = Color(0xFF13795B);
  static const Color warning = Color(0xFF8A5300);
  static const Color danger = Color(0xFFB3261E);
  static const Color info = Color(0xFF2563EB);

  static const Color lightCanvas = Color(0xFFF4F7FB);
  static const Color darkCanvas = Color(0xFF0E1726);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color darkSurface = Color(0xFF162033);
  static const Color lightOutline = Color(0xFFB3C0D4);
  static const Color darkOutline = Color(0xFF53627A);
}

class AppSpacing {
  AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();

  static const double sm = 12;
  static const double md = 18;
  static const double lg = 24;
  static const double pill = 999;
}

class AppShadows {
  AppShadows._();

  static const List<BoxShadow> subtle = <BoxShadow>[
    BoxShadow(
      color: Color(0x120A1830),
      blurRadius: 18,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> elevated = <BoxShadow>[
    BoxShadow(
      color: Color(0x1A0A1830),
      blurRadius: 28,
      offset: Offset(0, 12),
    ),
  ];
}

class AppTypography {
  AppTypography._();

  static TextTheme textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;
    final themed = GoogleFonts.interTextTheme(base);
    final bodyColor = brightness == Brightness.dark
        ? const Color(0xFFF4F7FB)
        : const Color(0xFF111827);
    final mutedColor = brightness == Brightness.dark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);
    return themed.copyWith(
      displayLarge: themed.displayLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: bodyColor,
        letterSpacing: -1.2,
      ),
      displayMedium: themed.displayMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: bodyColor,
        letterSpacing: -0.9,
      ),
      headlineLarge: themed.headlineLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: bodyColor,
        letterSpacing: -0.7,
      ),
      headlineMedium: themed.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: bodyColor,
        letterSpacing: -0.5,
      ),
      titleLarge: themed.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: bodyColor,
        letterSpacing: -0.25,
      ),
      titleMedium: themed.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: bodyColor,
      ),
      titleSmall: themed.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: bodyColor,
      ),
      bodyLarge: themed.bodyLarge?.copyWith(
        color: bodyColor,
        height: 1.45,
      ),
      bodyMedium: themed.bodyMedium?.copyWith(
        color: bodyColor,
        height: 1.45,
      ),
      bodySmall: themed.bodySmall?.copyWith(
        color: mutedColor,
        height: 1.4,
      ),
      labelLarge: themed.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: bodyColor,
      ),
      labelMedium: themed.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: mutedColor,
      ),
      labelSmall: themed.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: mutedColor,
      ),
    );
  }
}

class ChessCoachTheme {
  ChessCoachTheme._();

  static ThemeData light([ColorScheme? dynamicScheme]) {
    return _buildTheme(
      brightness: Brightness.light,
      dynamicScheme: dynamicScheme,
    );
  }

  static ThemeData dark([ColorScheme? dynamicScheme]) {
    return _buildTheme(
      brightness: Brightness.dark,
      dynamicScheme: dynamicScheme,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    ColorScheme? dynamicScheme,
  }) {
    final scheme = dynamicScheme ?? _seedScheme(brightness);
    final isDark = brightness == Brightness.dark;
    final textTheme = AppTypography.textTheme(brightness);
    final themed = isDark
        ? FlexThemeData.dark(
            colorScheme: scheme,
            useMaterial3: true,
            surfaceMode: FlexSurfaceMode.highScaffoldLowSurfaces,
            blendLevel: 24,
            visualDensity: VisualDensity.standard,
            subThemesData: _subThemes(isDark),
            textTheme: textTheme,
            scaffoldBackground: AppColors.darkCanvas,
            appBarBackground: scheme.surface,
          )
        : FlexThemeData.light(
            colorScheme: scheme,
            useMaterial3: true,
            surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
            blendLevel: 14,
            visualDensity: VisualDensity.standard,
            subThemesData: _subThemes(isDark),
            textTheme: textTheme,
            scaffoldBackground: AppColors.lightCanvas,
            appBarBackground: scheme.surface,
          );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: isDark ? 0.65 : 0.9),
      ),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    final interactiveBackground =
        isDark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest;
    final selectedContainer =
        isDark ? scheme.secondaryContainer : scheme.primaryContainer;
    final selectedForeground =
        isDark ? scheme.onSecondaryContainer : scheme.onPrimaryContainer;

    return themed.copyWith(
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor:
          isDark ? AppColors.darkCanvas : AppColors.lightCanvas,
      canvasColor: isDark ? AppColors.darkCanvas : AppColors.lightCanvas,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      extensions: const <ThemeExtension<dynamic>>[],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        toolbarTextStyle: textTheme.bodyMedium,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.surfaceContainerHighest,
          disabledForegroundColor: scheme.onSurfaceVariant,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          backgroundColor: scheme.secondary,
          foregroundColor: scheme.onSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          backgroundColor: interactiveBackground,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: cardShape,
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: interactiveBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        labelStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        hintStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.4),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.tertiaryContainer,
        foregroundColor: scheme.onTertiaryContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? const Color(0xFF1D293D) : const Color(0xFF10233F),
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: const Color(0xFFF8FAFC)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        actionTextColor: const Color(0xFF93C5FD),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        tileColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        selectedLabelStyle: textTheme.labelMedium,
        unselectedLabelStyle: textTheme.labelMedium,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: selectedContainer,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? selectedForeground : scheme.onSurfaceVariant,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium!.copyWith(
            color: selected ? selectedForeground : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          );
        }),
      ),
      chipTheme: themed.chipTheme.copyWith(
        backgroundColor: interactiveBackground,
        selectedColor: selectedContainer,
        disabledColor: scheme.surfaceContainerHighest,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        labelStyle: textTheme.labelMedium,
        secondaryLabelStyle: textTheme.labelMedium,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.8),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.secondary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.secondaryContainer;
          }
          return scheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.secondary;
          }
          return scheme.outline;
        }),
        thumbIcon: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Icon(Icons.check_rounded);
          }
          return const Icon(Icons.close_rounded);
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStatePropertyAll<Color>(scheme.primary),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: scheme.outlineVariant),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return selectedContainer;
            }
            return interactiveBackground;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return selectedForeground;
            }
            return scheme.onSurface;
          }),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        indicator: BoxDecoration(
          color: selectedContainer.withValues(alpha: isDark ? 0.92 : 0.86),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        dividerColor: scheme.outlineVariant.withValues(alpha: 0.6),
        labelColor: selectedForeground,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll<Color>(interactiveBackground),
        shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        surfaceTintColor:
            const WidgetStatePropertyAll<Color>(Colors.transparent),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.bodyMedium),
        hintStyle: WidgetStatePropertyAll<TextStyle?>(
          textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static FlexSubThemesData _subThemes(bool isDark) {
    return FlexSubThemesData(
      defaultRadius: AppRadius.md,
      buttonMinSize: const Size(0, 52),
      inputDecoratorIsFilled: true,
      inputDecoratorBorderType: FlexInputBorderType.outline,
      inputDecoratorRadius: AppRadius.sm,
      inputDecoratorUnfocusedBorderIsColored: true,
      inputDecoratorContentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      cardRadius: AppRadius.md,
      cardElevation: 0,
      chipRadius: AppRadius.pill,
      chipPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      fabRadius: AppRadius.md,
      dialogRadius: AppRadius.lg,
      navigationBarIndicatorRadius: AppRadius.md,
      navigationBarHeight: 72,
      navigationBarMutedUnselectedIcon: true,
      navigationBarMutedUnselectedLabel: true,
      navigationBarLabelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      navigationRailUseIndicator: true,
      navigationRailMutedUnselectedIcon: true,
      navigationRailMutedUnselectedLabel: true,
      alignedDropdown: true,
      blendOnColors: true,
      adaptiveSplash: FlexAdaptive.all(),
      appBarScrolledUnderElevation: 0,
      interactionEffects: true,
      useMaterial3Typography: true,
      elevatedButtonElevation: 0,
      thinBorderWidth: isDark ? 1.0 : 1.1,
      thickBorderWidth: 1.5,
    );
  }

  static ColorScheme _seedScheme(Brightness brightness) {
    return ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
      contrastLevel: 0.25,
    );
  }
}
