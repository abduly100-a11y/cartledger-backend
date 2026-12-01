// =============================================================================
// CARTLEDGER — DESIGN TOKENS & FINTECH THEME
// =============================================================================
// Description: Modern, high-trust consumer fintech design tokens.
// Features: Tabular figures for monetary amounts, 8px grid, WCAG AA contrast.
// =============================================================================

import 'package:flutter/material.dart';
import 'dart:ui';

class CartLedgerColors {
  // Brand & Accent
  static const Color primary = Color(0xFF176B52);
  static const Color primarySurface = Color(0xFFE8F3EF);

  // Typography & Content
  static const Color inkPrimary = Color(0xFF172B3A);
  static const Color inkSecondary = Color(0xFF64748B);

  // Backgrounds & Surfaces
  static const Color bgCanvas = Color(0xFFF7F9F8);
  static const Color bgSurface = Color(0xFFFFFFFF);
  static const Color borderSubtle = Color(0xFFE5EAE7);

  // Semantics & Status
  static const Color semanticSuccess = Color(0xFF219653); // Confirmed, lowest-price
  static const Color semanticWarning = Color(0xFFD97706); // Low confidence, discrepancy
  static const Color semanticError = Color(0xFFD64545);   // Destructive, failures
}

class CartLedgerTypography {
  static const String fontFamily = 'Inter';

  // Screen Title: 22px SemiBold
  static const TextStyle screenTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22.0,
    fontWeight: FontWeight.w600,
    color: CartLedgerColors.inkPrimary,
    letterSpacing: -0.2,
  );

  // Card Metric: 24px Bold (Tabular figures for currency amounts)
  static const TextStyle cardMetric = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24.0,
    fontWeight: FontWeight.w700,
    color: CartLedgerColors.inkPrimary,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // Section Header: 16px SemiBold
  static const TextStyle sectionHeader = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16.0,
    fontWeight: FontWeight.w600,
    color: CartLedgerColors.inkPrimary,
    letterSpacing: -0.1,
  );

  // Body Regular: 14px Regular
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    color: CartLedgerColors.inkPrimary,
    height: 1.4,
  );

  // Body Medium: 14px Medium
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.0,
    fontWeight: FontWeight.w500,
    color: CartLedgerColors.inkPrimary,
  );

  // Caption / Metadata: 12px Medium
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.0,
    fontWeight: FontWeight.w500,
    color: CartLedgerColors.inkSecondary,
  );

  // Monetary Amount Inline (Tabular figures)
  static const TextStyle amount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    color: CartLedgerColors.inkPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class CartLedgerGeometry {
  static const double grid = 8.0;
  static const double radiusCard = 12.0;
  static const double radiusInput = 12.0;
  static const double radiusButton = 10.0;
  static const double paddingHorizontal = 16.0;
  static const double minTouchTarget = 44.0;

  static final BorderRadius cardBorderRadius = BorderRadius.circular(radiusCard);
  static final BorderRadius inputBorderRadius = BorderRadius.circular(radiusInput);
  static final BorderRadius buttonBorderRadius = BorderRadius.circular(radiusButton);

  static const Border cardBorder = Border.fromBorderSide(
    BorderSide(color: CartLedgerColors.borderSubtle, width: 1.0),
  );
}

class CartLedgerTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: CartLedgerColors.bgCanvas,
      primaryColor: CartLedgerColors.primary,
      colorScheme: const ColorScheme.light(
        primary: CartLedgerColors.primary,
        onPrimary: Colors.white,
        surface: CartLedgerColors.bgSurface,
        onSurface: CartLedgerColors.inkPrimary,
        error: CartLedgerColors.semanticError,
        onError: Colors.white,
      ),
      fontFamily: CartLedgerTypography.fontFamily,
      cardTheme: CardThemeData(
        color: CartLedgerColors.bgSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: CartLedgerGeometry.cardBorderRadius,
          side: const BorderSide(color: CartLedgerColors.borderSubtle, width: 1.0),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: CartLedgerColors.bgSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        border: OutlineInputBorder(
          borderRadius: CartLedgerGeometry.inputBorderRadius,
          borderSide: const BorderSide(color: CartLedgerColors.borderSubtle, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: CartLedgerGeometry.inputBorderRadius,
          borderSide: const BorderSide(color: CartLedgerColors.borderSubtle, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: CartLedgerGeometry.inputBorderRadius,
          borderSide: const BorderSide(color: CartLedgerColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: CartLedgerGeometry.inputBorderRadius,
          borderSide: const BorderSide(color: CartLedgerColors.semanticError, width: 1.0),
        ),
        hintStyle: CartLedgerTypography.caption.copyWith(color: CartLedgerColors.inkSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: CartLedgerColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(CartLedgerGeometry.minTouchTarget, CartLedgerGeometry.minTouchTarget),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: CartLedgerGeometry.buttonBorderRadius,
          ),
          textStyle: CartLedgerTypography.bodyMedium.copyWith(color: Colors.white),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: CartLedgerColors.borderSubtle,
        thickness: 1.0,
        space: 1.0,
      ),
    );
  }
}
