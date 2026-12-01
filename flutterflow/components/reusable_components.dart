// =============================================================================
// CARTLEDGER — REUSABLE UI COMPONENTS
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../models/ledger_models.dart';
import '../custom_code/functions/display_unit_formatter.dart';

// -----------------------------------------------------------------------------
// 1. METRIC SUMMARY CARD
// -----------------------------------------------------------------------------
class MetricSummaryCard extends StatelessWidget {
  final String label;
  final String formattedValue;
  final String sublabel;
  final String? trendDelta;

  const MetricSummaryCard({
    super.key,
    required this.label,
    required this.formattedValue,
    required this.sublabel,
    this.trendDelta,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: CartLedgerTypography.caption),
            const SizedBox(height: 6.0),
            Text(formattedValue, style: CartLedgerTypography.cardMetric),
            const SizedBox(height: 6.0),
            Row(
              children: [
                if (trendDelta != null) ...[
                  Text(
                    trendDelta!,
                    style: CartLedgerTypography.caption.copyWith(
                      color: trendDelta!.startsWith('+') ? CartLedgerColors.semanticWarning : CartLedgerColors.semanticSuccess,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6.0),
                ],
                Text(sublabel, style: CartLedgerTypography.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 2. RECEIPT LIST CARD
// -----------------------------------------------------------------------------
class ReceiptListCard extends StatelessWidget {
  final ReceiptModel receipt;
  final VoidCallback onTap;

  const ReceiptListCard({
    super.key,
    required this.receipt,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isConfirmed = receipt.reviewStatus == 'confirmed';
    final hasDiscrepancy = receipt.hasMathDiscrepancy;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: CartLedgerGeometry.cardBorderRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receipt.merchantName,
                      style: CartLedgerTypography.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4.0),
                    Row(
                      children: [
                        Text(
                          receipt.purchaseDate.toIso8601String().split('T')[0],
                          style: CartLedgerTypography.caption,
                        ),
                        if (hasDiscrepancy && !isConfirmed) ...[
                          const SizedBox(width: 8.0),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                            decoration: BoxDecoration(
                              color: CartLedgerColors.semanticWarning.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                            child: Text(
                              'Discrepancy',
                              style: CartLedgerTypography.caption.copyWith(
                                color: CartLedgerColors.semanticWarning,
                                fontSize: 10.0,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    DisplayUnitFormatter.formatCurrency(receipt.total, receipt.currency),
                    style: CartLedgerTypography.amount,
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    isConfirmed ? 'Confirmed' : 'Needs Review',
                    style: CartLedgerTypography.caption.copyWith(
                      color: isConfirmed ? CartLedgerColors.semanticSuccess : CartLedgerColors.semanticWarning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 3. LINE ITEM REVIEW ROW (With Amber Low-Confidence Highlight)
// -----------------------------------------------------------------------------
class LineItemReviewRow extends StatelessWidget {
  final ItemModel item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const LineItemReviewRow({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLowConfidence = (item.confidenceScore ?? 1.0) < 0.8 || item.lowConfidenceFields.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 8.0),
      decoration: BoxDecoration(
        color: isLowConfidence ? CartLedgerColors.semanticWarning.withOpacity(0.08) : CartLedgerColors.bgSurface,
        borderRadius: CartLedgerGeometry.cardBorderRadius,
        border: Border.all(
          color: isLowConfidence ? CartLedgerColors.semanticWarning : CartLedgerColors.borderSubtle,
          width: isLowConfidence ? 1.5 : 1.0,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
        title: Text(item.originalName, style: CartLedgerTypography.bodyMedium),
        subtitle: Text(
          '${item.quantity} ${item.unit} • ${item.category}',
          style: CartLedgerTypography.caption,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              DisplayUnitFormatter.formatCurrency(item.lineTotal, 'USD'),
              style: CartLedgerTypography.amount,
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20.0, color: CartLedgerColors.inkSecondary),
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20.0, color: CartLedgerColors.semanticError),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. PRODUCT PRICE CARD (Price Book)
// -----------------------------------------------------------------------------
class ProductPriceCard extends StatelessWidget {
  final PriceBookSummaryModel summary;
  final VoidCallback onTap;

  const ProductPriceCard({
    super.key,
    required this.summary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: CartLedgerGeometry.cardBorderRadius,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(summary.displayName, style: CartLedgerTypography.sectionHeader),
                        if (summary.brand != null) ...[
                          const SizedBox(height: 2.0),
                          Text(summary.brand!, style: CartLedgerTypography.caption),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    DisplayUnitFormatter.formatCurrency(summary.latestPrice, 'USD'),
                    style: CartLedgerTypography.amount.copyWith(fontSize: 17.0),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              const Divider(),
              const SizedBox(height: 8.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Range: ${DisplayUnitFormatter.formatCurrency(summary.minPrice, 'USD')} - ${DisplayUnitFormatter.formatCurrency(summary.maxPrice, 'USD')}',
                    style: CartLedgerTypography.caption,
                  ),
                  Text(
                    '${summary.retailerCount} store${summary.retailerCount == 1 ? '' : 's'} • ${summary.purchaseCount} purchases',
                    style: CartLedgerTypography.caption,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 5. STORE PRICE COMPARISON ROW
// -----------------------------------------------------------------------------
class StorePriceComparisonRow extends StatelessWidget {
  final StoreComparisonModel comparison;
  final String currency;

  const StorePriceComparisonRow({
    super.key,
    required this.comparison,
    this.currency = 'USD',
  });

  @override
  Widget build(BuildContext context) {
    final unitPriceText = DisplayUnitFormatter.formatUnitPrice(
      pricePerBaseUnit: comparison.pricePerBaseUnit,
      baseUnit: comparison.baseUnit,
      currency: currency,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CartLedgerColors.borderSubtle, width: 1.0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(comparison.retailer, style: CartLedgerTypography.bodyMedium),
                    if (comparison.isLowest) ...[
                      const SizedBox(width: 8.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                        decoration: BoxDecoration(
                          color: CartLedgerColors.primarySurface,
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                        child: Text(
                          'Lowest',
                          style: CartLedgerTypography.caption.copyWith(
                            color: CartLedgerColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 10.0,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Recorded on ${comparison.latestDate.toIso8601String().split('T')[0]}',
                  style: CartLedgerTypography.caption,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DisplayUnitFormatter.formatCurrency(comparison.latestPrice, currency),
                style: CartLedgerTypography.amount,
              ),
              if (unitPriceText.isNotEmpty) ...[
                const SizedBox(height: 2.0),
                Text(unitPriceText, style: CartLedgerTypography.caption),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 6. CATEGORY SPEND ROW
// -----------------------------------------------------------------------------
class CategorySpendRow extends StatelessWidget {
  final String category;
  final double amount;
  final double percentage;
  final int itemCount;

  const CategorySpendRow({
    super.key,
    required this.category,
    required this.amount,
    required this.percentage,
    required this.itemCount,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category, style: CartLedgerTypography.bodyMedium),
                const SizedBox(height: 2.0),
                Text('$itemCount items • ${percentage.toStringAsFixed(1)}%', style: CartLedgerTypography.caption),
              ],
            ),
          ),
          Text(DisplayUnitFormatter.formatCurrency(amount, 'USD'), style: CartLedgerTypography.amount),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 7. STATE PLACEHOLDER VIEW (Loading, Empty, Error, Unconfigured)
// -----------------------------------------------------------------------------
enum PlaceholderType { loading, empty, error, unconfigured }

class StatePlaceholderView extends StatelessWidget {
  final PlaceholderType type;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StatePlaceholderView({
    super.key,
    required this.type,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color iconColor;

    switch (type) {
      case PlaceholderType.loading:
        return const Center(child: CircularProgressIndicator(color: CartLedgerColors.primary));
      case PlaceholderType.empty:
        icon = Icons.receipt_long_outlined;
        iconColor = CartLedgerColors.inkSecondary;
        break;
      case PlaceholderType.error:
        icon = Icons.error_outline;
        iconColor = CartLedgerColors.semanticError;
        break;
      case PlaceholderType.unconfigured:
        icon = Icons.tune_outlined;
        iconColor = CartLedgerColors.semanticWarning;
        break;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48.0, color: iconColor),
            const SizedBox(height: 16.0),
            Text(title, style: CartLedgerTypography.sectionHeader, textAlign: TextAlign.center),
            const SizedBox(height: 8.0),
            Text(
              message,
              style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24.0),
              ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 8. CONFIRM DIALOG (Optional typed confirmation for destructive actions)
// -----------------------------------------------------------------------------
class ConfirmDialog extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final bool isDestructive;
  final String? requireTypedText;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.isDestructive = false,
    this.requireTypedText,
  });

  @override
  State<ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<ConfirmDialog> {
  final TextEditingController _typedController = TextEditingController();
  bool _canConfirm = false;

  @override
  void initState() {
    super.initState();
    _canConfirm = widget.requireTypedText == null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: CartLedgerGeometry.cardBorderRadius),
      title: Text(widget.title, style: CartLedgerTypography.sectionHeader),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message, style: CartLedgerTypography.body),
          if (widget.requireTypedText != null) ...[
            const SizedBox(height: 16.0),
            Text(
              'Type "${widget.requireTypedText}" to confirm:',
              style: CartLedgerTypography.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8.0),
            TextField(
              controller: _typedController,
              onChanged: (val) {
                setState(() {
                  _canConfirm = val.trim() == widget.requireTypedText;
                });
              },
              decoration: InputDecoration(
                hintText: widget.requireTypedText,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel', style: TextStyle(color: CartLedgerColors.inkSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.isDestructive ? CartLedgerColors.semanticError : CartLedgerColors.primary,
          ),
          onPressed: _canConfirm ? () => Navigator.of(context).pop(true) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
