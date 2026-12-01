// =============================================================================
// CARTLEDGER — CUSTOM FUNCTION: DISPLAY UNIT & PRICE FORMATTER
// =============================================================================

import 'package:intl/intl.dart';

class DisplayUnitFormatter {
  /// Formats effective unit price into localized, familiar commercial units
  /// (e.g. $2.99 / lb, $0.18 / fl oz, $4.50 / gal, €3.20 / kg, $1.50 / ea)
  static String formatUnitPrice({
    required double? pricePerBaseUnit,
    required String? baseUnit,
    required String currency,
  }) {
    if (pricePerBaseUnit == null || baseUnit == null) {
      return '';
    }

    final currencySymbol = _getCurrencySymbol(currency);
    final numberFormat = NumberFormat('#,##0.00');

    if (baseUnit == 'each') {
      return '$currencySymbol${numberFormat.format(pricePerBaseUnit)} / ea';
    }

    // USD conventions: show $/lb for mass, $/fl oz or $/gal for volume
    if (currency == 'USD') {
      if (baseUnit == '100g') {
        // 1 lb = 4.5359237 * 100g
        final pricePerLb = pricePerBaseUnit * 4.5359237;
        return '$currencySymbol${numberFormat.format(pricePerLb)} / lb';
      } else if (baseUnit == '100ml') {
        // 1 fl oz = 0.295735 * 100ml
        final pricePerFlOz = pricePerBaseUnit * 0.295735;
        if (pricePerFlOz < 0.10) {
          // If less than 10 cents per oz, show $/gal (1 gal = 37.8541 * 100ml)
          final pricePerGal = pricePerBaseUnit * 37.85411784;
          return '$currencySymbol${numberFormat.format(pricePerGal)} / gal';
        }
        return '$currencySymbol${numberFormat.format(pricePerFlOz)} / fl oz';
      }
    } else {
      // Metric conventions (EUR, GBP, CAD, etc.)
      if (baseUnit == '100g') {
        final pricePerKg = pricePerBaseUnit * 10.0;
        return '$currencySymbol${numberFormat.format(pricePerKg)} / kg';
      } else if (baseUnit == '100ml') {
        final pricePerLiter = pricePerBaseUnit * 10.0;
        return '$currencySymbol${numberFormat.format(pricePerLiter)} / L';
      }
    }

    return '$currencySymbol${numberFormat.format(pricePerBaseUnit)} / $baseUnit';
  }

  static String formatCurrency(double amount, String currency) {
    final symbol = _getCurrencySymbol(currency);
    final format = NumberFormat('#,##0.00');
    return '$symbol${format.format(amount)}';
  }

  static String _getCurrencySymbol(String currencyCode) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
      case 'CAD':
      case 'AUD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'JPY':
        return '¥';
      default:
        return '$currencyCode ';
    }
  }
}
