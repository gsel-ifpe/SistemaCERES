import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// ─────────────────────────────────────────────────────────────
/// CERES Design System 2.0 — paleta oficial da marca
/// ─────────────────────────────────────────────────────────────
class AppColors {
  AppColors._();

  static const laranja = Color(0xFFEB5E25); // ação / destaque
  static const marrom = Color(0xFF77332C); // texto forte / títulos
  static const verdeClaro = Color(0xFF7F8C67); // sálvia / neutro
  static const verdeEscuro = Color(0xFF00493D); // marca / sidebar
  static const verdeAgua = Color(0xFF79B9B8); // info / secundário
  static const branco = Color(0xFFE5DFDA); // base da marca

  // Tons utilitários derivados
  static const fundo = Color(0xFFF3EFE9); // fundo geral (off-white)
  static const superficie = Color(0xFFFFFFFF); // cards
  static const superficie2 = Color(0xFFFAF7F2); // cards alternativos
  static const texto = Color(0xFF2B2320); // texto principal
  static const textoFraco = Color(0xFF8A817A); // texto secundário
  static const borda = Color(0xFFE4DCD3);

  static const sucesso = Color(0xFF1D9E75);
  static const alerta = Color(0xFFE8A13A);
  static const erro = Color(0xFFD0432E);

  // Gradientes da marca
  static const gradVerde = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00574A), verdeEscuro],
  );

  static const gradLaranja = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF47B45), laranja],
  );

  static const gradAgua = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [verdeAgua, Color(0xFF5FA3A2)],
  );
}

/// Espaçamentos e raios consistentes
class AppSpacing {
  AppSpacing._();
  static const xs = 6.0;
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 36.0;
}

class AppRadii {
  AppRadii._();
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 30.0;
}

/// Sombras suaves reutilizáveis
class AppShadows {
  AppShadows._();
  static List<BoxShadow> soft = [
    BoxShadow(
      color: AppColors.marrom.withOpacity(0.07),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];
  static List<BoxShadow> lifted = [
    BoxShadow(
      color: AppColors.marrom.withOpacity(0.14),
      blurRadius: 28,
      offset: const Offset(0, 14),
    ),
  ];
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: AppColors.texto,
      displayColor: AppColors.marrom,
    );

    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.verdeEscuro,
      onPrimary: Colors.white,
      secondary: AppColors.laranja,
      onSecondary: Colors.white,
      tertiary: AppColors.verdeAgua,
      onTertiary: Color(0xFF06302A),
      error: AppColors.erro,
      onError: Colors.white,
      surface: AppColors.superficie,
      onSurface: AppColors.texto,
      surfaceContainerHighest: AppColors.superficie2,
      outline: AppColors.borda,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.fundo,
      textTheme: textTheme,
      canvasColor: AppColors.superficie,
      dividerTheme: const DividerThemeData(
        color: AppColors.borda,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: const BorderSide(color: AppColors.borda),
        ),
        margin: EdgeInsets.zero,
      ),
      iconTheme: const IconThemeData(color: AppColors.verdeEscuro),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.laranja,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.verdeEscuro),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.verdeEscuro,
          side: const BorderSide(color: AppColors.verdeEscuro, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? AppColors.laranja : Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.laranja.withOpacity(0.35)
                : AppColors.borda),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.laranja,
        thumbColor: AppColors.laranja,
        inactiveTrackColor: AppColors.verdeAgua.withOpacity(0.3),
        overlayColor: AppColors.laranja.withOpacity(0.15),
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.laranja),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.superficie2,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: const TextStyle(color: AppColors.textoFraco),
        labelStyle: const TextStyle(color: AppColors.textoFraco),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.borda),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.borda),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.laranja, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.marrom,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: const BorderSide(color: AppColors.borda),
        ),
      ),
      // Transições de página suaves em todas as plataformas (mobile + web)
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeThroughTransitions(),
          TargetPlatform.iOS: _FadeThroughTransitions(),
          TargetPlatform.windows: _FadeThroughTransitions(),
          TargetPlatform.macOS: _FadeThroughTransitions(),
          TargetPlatform.linux: _FadeThroughTransitions(),
          TargetPlatform.fuchsia: _FadeThroughTransitions(),
        },
      ),
    );
  }

  static const SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  );
}

/// Transição fade + leve subida, usada globalmente nas rotas.
class _FadeThroughTransitions extends PageTransitionsBuilder {
  const _FadeThroughTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved =
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
