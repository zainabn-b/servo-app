import 'package:flutter/material.dart';

/// Shared visual design tokens and reusable UI primitives for ServO.
/// Purely presentational — contains no business logic or data operations.
class ServoColors {
  static const Color navy = Color(0xFF0C2047);
  static const Color navyDeep = Color(0xFF071430);
  static const Color primary = Color(0xFF1769E8);
  static const Color primaryDark = Color(0xFF0F4EC0);
  static const Color sky = Color(0xFF4AA3FF);
  static const Color skyLight = Color(0xFF90C8FF);

  static const Color background = Color(0xFFF0F5FC);
  static const Color backgroundSoft = Color(0xFFE6F0FF);
  static const Color surface = Colors.white;
  static const Color surfaceTint = Color(0xFFF7FAFF);

  static const Color border = Color(0xFFD9E6FA);
  static const Color borderStrong = Color(0xFFBAD2F7);

  static const Color textPrimary = Color(0xFF0E2347);
  static const Color textSecondary = Color(0xFF4A5E7A);
  static const Color textMuted = Color(0xFF798BA6);

  static const Color success = Color(0xFF10854B);
  static const Color successBg = Color(0xFFE8F8F0);
  static const Color warning = Color(0xFFB85607);
  static const Color warningBg = Color(0xFFFFF4E3);
  static const Color danger = Color(0xFFD13438);
  static const Color dangerBg = Color(0xFFFEEEEE);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF1E75F5), Color(0xFF124EB8), Color(0xFF0B2556)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFF489BFF), Color(0xFF1769E8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softSurfaceGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFF3F8FF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

class ServoTheme {
  static ThemeData buildTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: ServoColors.primary,
      primary: ServoColors.primary,
      secondary: ServoColors.sky,
      surface: ServoColors.surface,
      error: ServoColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ServoColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ServoColors.navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: ServoColors.navy,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.35,
        ),
        iconTheme: IconThemeData(color: ServoColors.navy),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: ServoColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: const TextStyle(
          color: ServoColors.navy,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: ServoColors.primary,
        unselectedItemColor: ServoColors.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 12,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ServoColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: ServoColors.primary.withValues(alpha: 0.28),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ServoColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ServoColors.primary,
          side: const BorderSide(color: ServoColors.borderStrong, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ServoColors.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: ServoColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: ServoColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: ServoColors.primary, width: 1.7),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: ServoColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: ServoColors.danger, width: 1.7),
        ),
        filled: true,
        fillColor: ServoColors.surfaceTint,
        labelStyle: const TextStyle(
          color: ServoColors.textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: const TextStyle(color: ServoColors.textMuted, fontSize: 13.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: ServoColors.border,
        thickness: 1,
      ),
    );
  }
}

/// Soft elevated white card with layered blue-tinted shadow and crisp border.
class ServoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final Color? shadowColor;

  const ServoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = 20,
    this.color,
    this.borderColor,
    this.onTap,
    this.shadowColor,
  });

  @override
  Widget build(BuildContext context) {
    final shadowBase = shadowColor ?? ServoColors.primary;
    final decoration = BoxDecoration(
      color: color ?? ServoColors.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? ServoColors.border),
      boxShadow: [
        BoxShadow(
          color: shadowBase.withValues(alpha: 0.08),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: ServoColors.navy.withValues(alpha: 0.03),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    );

    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: onTap == null ? decoration : null,
      child: child,
    );

    if (onTap == null) {
      return margin == null ? content : Padding(padding: margin!, child: content);
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color ?? ServoColors.surface,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          hoverColor: ServoColors.backgroundSoft.withValues(alpha: 0.5),
          splashColor: ServoColors.primary.withValues(alpha: 0.08),
          child: Ink(
            decoration: decoration,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Decorative gradient container with subtle ambient orbs for hero banners.
class ServoHeroContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius borderRadius;
  final Gradient gradient;

  const ServoHeroContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.margin,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.gradient = ServoColors.heroGradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: ServoColors.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -36,
            right: -28,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            bottom: -48,
            left: -24,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ServoColors.sky.withValues(alpha: 0.14),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Clean status badge pill.
class ServoStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const ServoStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Visual horizontal step indicator for booking / job progress.
class ServoWorkflowStepper extends StatelessWidget {
  final List<String> steps;
  final int currentStep; // 0-indexed, or steps.length when all completed

  const ServoWorkflowStepper({
    super.key,
    required this.steps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final stepIndex = i ~/ 2;
          final completed = stepIndex < currentStep;
          return Expanded(
            child: Container(
              height: 2.5,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color:
                    completed
                        ? ServoColors.primary
                        : ServoColors.borderStrong.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          );
        }
        final stepIndex = i ~/ 2;
        final done = stepIndex < currentStep;
        final active = stepIndex == currentStep;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color:
                    done
                        ? ServoColors.success
                        : active
                        ? ServoColors.primary
                        : ServoColors.surfaceTint,
                shape: BoxShape.circle,
                border: Border.all(
                  color:
                      done
                          ? ServoColors.success
                          : active
                          ? ServoColors.primary
                          : ServoColors.borderStrong,
                  width: 1.5,
                ),
                boxShadow:
                    active
                        ? [
                          BoxShadow(
                            color: ServoColors.primary.withValues(alpha: 0.25),
                            blurRadius: 8,
                          ),
                        ]
                        : [],
              ),
              child: Icon(
                done
                    ? Icons.check_rounded
                    : active
                    ? Icons.radio_button_checked_rounded
                    : Icons.circle,
                size: done ? 15 : (active ? 14 : 7),
                color:
                    done || active ? Colors.white : ServoColors.borderStrong,
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              width: 62,
              child: Text(
                steps[stepIndex],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: active || done ? FontWeight.w700 : FontWeight.w500,
                  color:
                      active
                          ? ServoColors.primary
                          : done
                          ? ServoColors.navy
                          : ServoColors.textMuted,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// Consistent section header with optional trailing action.
class ServoSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const ServoSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: ServoColors.navy,
                  letterSpacing: -0.35,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ServoColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Polished empty or error state view.
class ServoStateView extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String message;
  final Widget? action;

  const ServoStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? ServoColors.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.14),
                      color.withValues(alpha: 0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.22)),
                ),
                child: Icon(icon, size: 38, color: color),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ServoColors.navy,
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ServoColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable ServO brand mark badge.
class ServoBrandMark extends StatelessWidget {
  final double size;
  final double radius;

  const ServoBrandMark({super.key, this.size = 44, this.radius = 14});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: ServoColors.heroGradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: ServoColors.primary.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(
        Icons.home_repair_service_rounded,
        color: Colors.white,
        size: size * 0.54,
      ),
    );
  }
}
