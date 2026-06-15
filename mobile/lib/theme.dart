import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The design system tokens, colors, and typography for the Sepia theme.
class IndustrialSepiaTheme {
  // Brand Color Palettes
  static const Color surfaceBase = Color(0xFFF4ECD8);       // Richer Aged Book Page Cream
  static const Color surfaceContainer = Color(0xFFEADFCA);  // Richer Warm Sand
  static const Color onSurface = Color(0xFF1C1C17);         // High-contrast Charcoal
  static const Color primaryDark = Color(0xFF271310);       // Dark Chocolate
  static const Color secondaryCoffee = Color(0xFF75584D);   // Roasted Coffee
  static const Color dividerBrown = Color(0xFFD1C7BB);      // Dusty Brown Border
  static const Color accentOrange = Color(0xFFFED7CA);      // Secondary active/wanted highlight
  static const Color errorRed = Color(0xFFBA1A1A);

  /// Generates the standard [ThemeData] using the industrial sepia color palette.
  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: surfaceBase,
      dividerColor: dividerBrown,
      colorScheme: const ColorScheme.light(
        primary: primaryDark,
        onPrimary: surfaceBase,
        secondary: secondaryCoffee,
        onSecondary: surfaceBase,
        surface: surfaceBase,
        onSurface: onSurface,
        error: errorRed,
      ),
      textTheme: GoogleFonts.interTextTheme().copyWith(
        headlineLarge: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 36,
          height: 1.1,
          letterSpacing: -0.8,
          color: onSurface,
        ),
        headlineMedium: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 28,
          height: 1.2,
          letterSpacing: -0.4,
          color: onSurface,
        ),
        titleLarge: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 22,
          height: 1.3,
          color: onSurface,
        ),
        bodyLarge: const TextStyle(
          fontWeight: FontWeight.normal,
          fontSize: 18,
          height: 1.6,
          color: onSurface,
        ),
        bodyMedium: const TextStyle(
          fontWeight: FontWeight.normal,
          fontSize: 16,
          height: 1.5,
          color: onSurface,
        ),
        labelMedium: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          letterSpacing: 0.7,
        ),
        labelSmall: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: secondaryCoffee,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainer,
        labelStyle: TextStyle(color: secondaryCoffee),
        floatingLabelStyle: TextStyle(color: primaryDark),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: dividerBrown, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: dividerBrown, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: primaryDark, width: 1.5),
        ),
      ),
    );
  }
}

/// A custom flat brutalist button following the industrial sepia aesthetics.
class SepiaButton extends StatelessWidget {
  /// The text displayed on the button.
  final String text;

  /// The callback executed when the button is tapped.
  final VoidCallback? onClick;

  /// Whether this is a secondary outlined button style.
  final bool isSecondary;

  /// Whether to display a loading progress indicator instead of the text.
  final bool isLoading;

  /// Creates a [SepiaButton] instance.
  const SepiaButton({
    super.key,
    required this.text,
    required this.onClick,
    this.isSecondary = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEnabled = onClick != null && !isLoading;

    Color buttonColor = isSecondary 
        ? Colors.transparent 
        : (isEnabled ? IndustrialSepiaTheme.primaryDark : IndustrialSepiaTheme.surfaceContainer);
    Color textColor = isSecondary 
        ? (isEnabled ? IndustrialSepiaTheme.primaryDark : IndustrialSepiaTheme.secondaryCoffee)
        : (isEnabled ? IndustrialSepiaTheme.surfaceBase : IndustrialSepiaTheme.secondaryCoffee);
    BorderSide border = BorderSide(
      color: isSecondary 
          ? (isEnabled ? IndustrialSepiaTheme.primaryDark : IndustrialSepiaTheme.dividerBrown)
          : (isEnabled ? IndustrialSepiaTheme.primaryDark : IndustrialSepiaTheme.dividerBrown),
      width: 1.0,
    );

    return Material(
      color: buttonColor,
      child: InkWell(
        onTap: isEnabled ? onClick : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            border: Border.fromBorderSide(border),
          ),
          child: Center(
            child: isLoading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(textColor),
                    ),
                  )
                : Text(
                    text.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: textColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A custom flat info banner with an optional icon.
class BrutalistBanner extends StatelessWidget {
  /// The description text printed in the banner.
  final String text;

  /// The optional leading icon.
  final IconData? icon;

  /// The background fill color of the banner box.
  final Color backgroundColor;

  /// Creates a [BrutalistBanner] instance.
  const BrutalistBanner({
    super.key,
    required this.text,
    this.icon,
    this.backgroundColor = IndustrialSepiaTheme.surfaceContainer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: IndustrialSepiaTheme.primaryDark),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
