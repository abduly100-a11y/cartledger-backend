// =============================================================================
// CARTLEDGER — SCREEN B: HOME DASHBOARD & SPEND ANALYTICS
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../models/ledger_models.dart';
import '../services/supabase_service.dart';
import '../app_state/app_state.dart';
import '../custom_code/functions/display_unit_formatter.dart';
import '../components/reusable_components.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onScanReceiptTap;
  final VoidCallback onReviewQueueTap;
  final Function(ReceiptModel) onReceiptTap;

  const HomeScreen({
    super.key,
    required this.onScanReceiptTap,
    required this.onReviewQueueTap,
    required this.onReceiptTap,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = true;
  DashboardMetricsModel? _metrics;
  List<ReceiptModel> _recentReceipts = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, 1);
      final end = DateTime(now.year, now.month + 1, 0);

      // 1. Fetch dashboard metrics
      final metrics = await SupabaseService().getDashboardMetrics(
        start: start,
        end: end,
        granularity: 'month',
      );

      // 2. Fetch 5 most recent confirmed receipts
      final recent = await SupabaseService().searchReceipts(
        status: 'confirmed',
        sort: 'newest',
      );

      // 3. Fetch count of receipts waiting in needs_review queue
      final pending = await SupabaseService().searchReceipts(
        status: 'needs_review',
      );
      CartLedgerAppState().setNeedsReviewCount(pending.length);

      if (mounted) {
        setState(() {
          _metrics = metrics;
          _recentReceipts = recent.take(5).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getTimeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final appState = CartLedgerAppState();

    if (_isLoading) {
      return const Scaffold(
        body: StatePlaceholderView(
          type: PlaceholderType.loading,
          title: 'Loading Ledger',
          message: 'Aggregating your confirmed purchases...',
        ),
      );
    }

    final currency = _metrics?.currency ?? 'USD';

    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_getTimeGreeting(), style: CartLedgerTypography.caption),
            const SizedBox(height: 2.0),
            Text(appState.email?.split('@').first ?? 'User', style: CartLedgerTypography.sectionHeader),
          ],
        ),
        actions: [
          if (appState.needsReviewCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: ActionChip(
                backgroundColor: CartLedgerColors.semanticWarning.withOpacity(0.12),
                side: BorderSide.none,
                label: Text(
                  '${appState.needsReviewCount} to review',
                  style: CartLedgerTypography.caption.copyWith(
                    color: CartLedgerColors.semanticWarning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: widget.onReviewQueueTap,
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        color: CartLedgerColors.primary,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Period Selector Pill Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('This Month'),
                    selected: true,
                    selectedColor: CartLedgerColors.primarySurface,
                    labelStyle: TextStyle(color: CartLedgerColors.primary, fontWeight: FontWeight.w600),
                    onSelected: (_) {},
                  ),
                  const SizedBox(width: 8.0),
                  ChoiceChip(
                    label: const Text('Last Month'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  const SizedBox(width: 8.0),
                  ChoiceChip(
                    label: const Text('This Year'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16.0),

            // Excluded Foreign Currency Banner (Single-Currency Aggregation Rule)
            if ((_metrics?.excludedOtherCurrencyCount ?? 0) > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                decoration: BoxDecoration(
                  color: CartLedgerColors.bgSurface,
                  borderRadius: CartLedgerGeometry.cardBorderRadius,
                  border: Border.all(color: CartLedgerColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16.0, color: CartLedgerColors.inkSecondary),
                    const SizedBox(width: 8.0),
                    Text(
                      '${_metrics!.excludedOtherCurrencyCount} receipt(s) in other currencies excluded from totals',
                      style: CartLedgerTypography.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16.0),
            ],

            // 4 KPI Metric Cards (2x2 Grid)
            Row(
              children: [
                Expanded(
                  child: MetricSummaryCard(
                    label: 'Total Spend',
                    formattedValue: DisplayUnitFormatter.formatCurrency(_metrics?.totalSpend ?? 0.0, currency),
                    sublabel: 'Confirmed',
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: MetricSummaryCard(
                    label: 'Receipts',
                    formattedValue: '${_metrics?.receiptCount ?? 0}',
                    sublabel: 'Confirmed trips',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),
            Row(
              children: [
                Expanded(
                  child: MetricSummaryCard(
                    label: 'Items Bought',
                    formattedValue: '${_metrics?.itemCount ?? 0}',
                    sublabel: 'Unique items',
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: MetricSummaryCard(
                    label: 'Avg. Receipt',
                    formattedValue: DisplayUnitFormatter.formatCurrency(_metrics?.averageReceiptTotal ?? 0.0, currency),
                    sublabel: 'Per trip',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24.0),

            // Category Spend Breakdown
            Text('Spending by Category', style: CartLedgerTypography.sectionHeader),
            const SizedBox(height: 8.0),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: (_metrics?.categoryBreakdown.isEmpty ?? true)
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20.0),
                        child: Text(
                          'Spending shows here once you confirm a receipt. Drafts and receipts waiting for review are never counted.',
                          style: CartLedgerTypography.caption,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : Column(
                        children: _metrics!.categoryBreakdown.map((cat) {
                          return CategorySpendRow(
                            category: cat['category'] as String,
                            amount: (cat['amount'] as num).toDouble(),
                            percentage: (cat['percentage'] as num).toDouble(),
                            itemCount: (cat['item_count'] as num).toInt(),
                          );
                        }).toList(),
                      ),
              ),
            ),
            const SizedBox(height: 24.0),

            // Top 5 Retailers
            Text('Top Retailers', style: CartLedgerTypography.sectionHeader),
            const SizedBox(height: 8.0),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: (_metrics?.topRetailers.isEmpty ?? true)
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Text('No retailer data for this period', style: CartLedgerTypography.caption),
                      )
                    : Column(
                        children: _metrics!.topRetailers.map((store) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(store['merchant_name'] as String, style: CartLedgerTypography.bodyMedium),
                                Text(
                                  DisplayUnitFormatter.formatCurrency((store['amount'] as num).toDouble(), currency),
                                  style: CartLedgerTypography.amount,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ),
            const SizedBox(height: 24.0),

            // Recent Confirmed Receipts
            Text('Recent Confirmed Receipts', style: CartLedgerTypography.sectionHeader),
            const SizedBox(height: 8.0),
            if (_recentReceipts.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Text(
                    'Scan or type your first receipt to start your ledger.',
                    style: CartLedgerTypography.caption,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ..._recentReceipts.map((r) => ReceiptListCard(
                    receipt: r,
                    onTap: () => widget.onReceiptTap(r),
                  )),
            const SizedBox(height: 80.0), // clearance for bottom CTA
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: CartLedgerColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('+ Scan Receipt', style: TextStyle(fontWeight: FontWeight.w600)),
        onPressed: widget.onScanReceiptTap,
      ),
    );
  }
}
