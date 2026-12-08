import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

ThemeData workflowTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF02786C),
    brightness: brightness,
    primary: dark ? const Color(0xFF84E4CC) : const Color(0xFF006457),
    onPrimary: dark ? const Color(0xFF00382F) : Colors.white,
    surface: dark ? const Color(0xFF181E22) : const Color(0xFFF9FAF7),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  final text = GoogleFonts.dmSansTextTheme(base.textTheme)
      .apply(bodyColor: colors.onSurface, displayColor: colors.onSurface);
  final background = dark ? const Color(0xFF101518) : const Color(0xFFF0F3EF);
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
    ),
  );
}
