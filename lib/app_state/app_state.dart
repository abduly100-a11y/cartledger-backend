// =============================================================================
// CARTLEDGER — APP STATE (GLOBAL & REACTIVE)
// =============================================================================

import 'package:flutter/foundation.dart';
import '../models/ledger_models.dart';

enum TimePeriodFilter { thisWeek, thisMonth, lastMonth, thisYear, custom }

class CartLedgerAppState extends ChangeNotifier {
  static final CartLedgerAppState _instance = CartLedgerAppState._internal();
  factory CartLedgerAppState() => _instance;
  CartLedgerAppState._internal();

  // 1. User & Session State
  String? _userId;
  String? _email;
  String _preferredCurrency = 'USD';
  String _timezone = 'America/New_York';
  bool _onboardingCompleted = false;

  String? get userId => _userId;
  String? get email => _email;
  String get preferredCurrency => _preferredCurrency;
  String get timezone => _timezone;
  bool get onboardingCompleted => _onboardingCompleted;

  void setUserSession({
    required String userId,
    required String email,
    String preferredCurrency = 'USD',
    String timezone = 'America/New_York',
    bool onboardingCompleted = false,
  }) {
    _userId = userId;
    _email = email;
    _preferredCurrency = preferredCurrency;
    _timezone = timezone;
    _onboardingCompleted = onboardingCompleted;
    notifyListeners();
  }

  void clearSession() {
    _userId = null;
    _email = null;
    _onboardingCompleted = false;
    _activeReviewReceipt = null;
    _activeReviewItems.clear();
    notifyListeners();
  }

  // 2. Navigation & Queue Badges
  int _needsReviewCount = 0;
  int get needsReviewCount => _needsReviewCount;

  void setNeedsReviewCount(int count) {
    _needsReviewCount = count;
    notifyListeners();
  }

  // 3. Analytics Filters
  TimePeriodFilter _selectedPeriod = TimePeriodFilter.thisMonth;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  TimePeriodFilter get selectedPeriod => _selectedPeriod;
  DateTime? get customStartDate => _customStartDate;
  DateTime? get customEndDate => _customEndDate;

  void setSelectedPeriod(TimePeriodFilter period, {DateTime? start, DateTime? end}) {
    _selectedPeriod = period;
    _customStartDate = start;
    _customEndDate = end;
    notifyListeners();
  }

  // 4. Receipt Review Active Draft State
  ReceiptModel? _activeReviewReceipt;
  List<ItemModel> _activeReviewItems = [];

  ReceiptModel? get activeReviewReceipt => _activeReviewReceipt;
  List<ItemModel> get activeReviewItems => _activeReviewItems;

  void setActiveReviewDraft(ReceiptModel receipt, List<ItemModel> items) {
    _activeReviewReceipt = receipt;
    _activeReviewItems = List.from(items);
    notifyListeners();
  }

  void updateReviewItem(int index, ItemModel updatedItem) {
    if (index >= 0 && index < _activeReviewItems.length) {
      _activeReviewItems[index] = updatedItem;
      notifyListeners();
    }
  }

  void addReviewItem(ItemModel newItem) {
    _activeReviewItems.add(newItem);
    notifyListeners();
  }

  void removeReviewItem(int index) {
    if (index >= 0 && index < _activeReviewItems.length) {
      _activeReviewItems.removeAt(index);
      notifyListeners();
    }
  }

  // Live Discrepancy Calculation for Receipt Review (Display only, never mutates amounts)
  double computeLiveDiscrepancy() {
    if (_activeReviewReceipt == null) return 0.0;
    final double sumLines = _activeReviewItems.fold(0.0, (acc, item) => acc + item.lineTotal);
    final double subtotal = _activeReviewReceipt!.subtotal ?? sumLines;
    final double computedTotal = subtotal - _activeReviewReceipt!.discountTotal + _activeReviewReceipt!.tax + _activeReviewReceipt!.depositTotal;
    return (computedTotal - _activeReviewReceipt!.total).abs();
  }
}
