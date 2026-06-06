import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme/app_theme.dart';

// ── Estilos do login (atualizados para a paleta da marca) ──
TextStyle kLoginTitleStyle(Size size) => GoogleFonts.poppins(
      fontSize: (size.height * 0.052).clamp(28, 52),
      fontWeight: FontWeight.w700,
      color: AppColors.marrom,
    );

TextStyle kLoginSubtitleStyle(Size size) => GoogleFonts.poppins(
      fontSize: (size.height * 0.020).clamp(13, 18),
      color: AppColors.textoFraco,
      height: 1.4,
    );

TextStyle kLoginTermsAndPrivacyStyle(Size size) =>
    GoogleFonts.poppins(fontSize: 15, color: AppColors.textoFraco, height: 1.5);

TextStyle kHaveAnAccountStyle(Size size) => GoogleFonts.poppins(
    fontSize: (size.height * 0.020).clamp(12, 16), color: AppColors.texto);

TextStyle kLoginOrSignUpTextStyle(Size size) => GoogleFonts.poppins(
      fontSize: (size.height * 0.020).clamp(12, 16),
      fontWeight: FontWeight.w600,
      color: AppColors.verdeAgua,
    );

TextStyle kTextFormFieldStyle() =>
    GoogleFonts.poppins(color: AppColors.texto, fontSize: 15);

// ── Compat: cores antigas re-apontadas para a paleta nova ──
const primaryColor = AppColors.verdeEscuro;
const secondaryColor = AppColors.marrom;
const bgColor = AppColors.fundo;

const defaultPadding = 16.0;
