// =============================================================================
// CARTLEDGER — CUSTOM WIDGET: RECEIPT REVIEW CANVAS
// =============================================================================
// Description: Encapsulated reactive review canvas managing zoomable page preview,
//              live discrepancy recalculation, low-confidence amber highlights,
//              inline item adding/editing/deletion, and atomic confirmation.
// =============================================================================

import 'package:flutter/material.dart';
import '../../theme/design_tokens.dart';
import '../../models/ledger_models.dart';
import '../../services/supabase_service.dart';
import '../actions/signed_url_helper.dart';
import '../functions/display_unit_formatter.dart';
import '../../components/reusable_components.dart';

class ReceiptReviewCanvas extends StatefulWidget {
  final ReceiptModel receipt;
  final List<ItemModel> initialItems;
  final VoidCallback onSaved;
  final VoidCallback onCancelled;

  const ReceiptReviewCanvas({
    super.key,
    required this.receipt,
    required this.initialItems,
    required this.onSaved,
    required this.onCancelled,
  });

  @override
  State<ReceiptReviewCanvas> createState() => _ReceiptReviewCanvasState();
}

class _ReceiptReviewCanvasState extends State<ReceiptReviewCanvas> {
  late TextEditingController _merchantController;
  late TextEditingController _totalController;
  late TextEditingController _subtotalController;
  late TextEditingController _taxController;
  late TextEditingController _discountController;

  late List<ItemModel> _items;
  List<String> _pageSignedUrls = [];
  int _selectedPageIndex = 0;
  bool _isLoadingPages = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _merchantController = TextEditingController(text: widget.receipt.merchantName);
    _totalController = TextEditingController(text: widget.receipt.total.toStringAsFixed(2));
    _subtotalController = TextEditingController(text: widget.receipt.subtotal?.toStringAsFixed(2) ?? '');
    _taxController = TextEditingController(text: widget.receipt.tax.toStringAsFixed(2));
    _discountController = TextEditingController(text: widget.receipt.discountTotal.toStringAsFixed(2));
    _items = List.from(widget.initialItems);

    _loadSignedUrls();
  }

  Future<void> _loadSignedUrls() async {
    if (widget.receipt.filePaths.isEmpty) {
      setState(() => _isLoadingPages = false);
      return;
    }

    try {
      final urls = await SignedUrlHelper.getReceiptPageSignedUrls(widget.receipt.filePaths);
      if (mounted) {
        setState(() {
          _pageSignedUrls = urls;
          _isLoadingPages = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPages = false);
    }
  }

  double _computeDiscrepancy() {
    final double sumLines = _items.fold(0.0, (acc, item) => acc + item.lineTotal);
    final double? subtotal = double.tryParse(_subtotalController.text);
    final double tax = double.tryParse(_taxController.text) ?? 0.0;
    final double discount = double.tryParse(_discountController.text) ?? 0.0;
    final double total = double.tryParse(_totalController.text) ?? sumLines;

    final double computedTotal = (subtotal ?? sumLines) - discount + tax;
    return (computedTotal - total).abs();
  }

  Future<void> _confirmAndSave() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot confirm a receipt with 0 line items')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final receiptHeader = {
        'merchant_name': _merchantController.text.trim(),
        'subtotal': double.tryParse(_subtotalController.text),
        'tax': double.tryParse(_taxController.text) ?? 0.0,
        'discount_total': double.tryParse(_discountController.text) ?? 0.0,
        'total': double.tryParse(_totalController.text) ?? 0.0,
        'currency': widget.receipt.currency,
        'purchase_date': widget.receipt.purchaseDate.toIso8601String().split('T')[0],
      };

      final itemsPayload = _items.map((it) => it.toJson()).toList();

      await SupabaseService().confirmReceipt(
        receiptId: widget.receipt.id,
        receiptHeader: receiptHeader,
        items: itemsPayload,
      );

      if (mounted) {
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Confirmation failed: $e'), backgroundColor: CartLedgerColors.semanticError),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showItemEditSheet({ItemModel? itemToEdit, int? editIndex}) {
    final isNew = itemToEdit == null;
    final nameCtrl = TextEditingController(text: itemToEdit?.originalName ?? '');
    final qtyCtrl = TextEditingController(text: itemToEdit?.quantity.toString() ?? '1');
    final unitCtrl = TextEditingController(text: itemToEdit?.unit ?? 'each');
    final totalCtrl = TextEditingController(text: itemToEdit?.lineTotal.toStringAsFixed(2) ?? '0.00');
    String selectedCategory = itemToEdit?.category ?? 'Other';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: CartLedgerColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16.0,
            left: 16.0,
            right: 16.0,
            top: 20.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isNew ? 'Add Item' : 'Edit Item', style: CartLedgerTypography.sectionHeader),
              const SizedBox(height: 16.0),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Item Name'),
              ),
              const SizedBox(height: 12.0),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Quantity'),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(labelText: 'Unit (lb, oz, each)'),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: totalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Line Total (\$)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16.0),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48.0)),
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final qty = double.tryParse(qtyCtrl.text) ?? 1.0;
                  final total = double.tryParse(totalCtrl.text) ?? 0.0;
                  if (name.isEmpty) return;

                  final newItem = ItemModel(
                    id: itemToEdit?.id ?? '',
                    receiptId: widget.receipt.id,
                    originalName: name,
                    normalizedName: name.toLowerCase(),
                    category: selectedCategory,
                    quantity: qty,
                    unit: unitCtrl.text.trim().toLowerCase(),
                    lineTotal: total,
                    confidenceScore: 1.0, // Manual edit clears low confidence
                    lowConfidenceFields: [],
                  );

                  setState(() {
                    if (isNew) {
                      _items.add(newItem);
                    } else if (editIndex != null) {
                      _items[editIndex] = newItem;
                    }
                  });

                  Navigator.pop(ctx);
                },
                child: Text(isNew ? 'Add Line Item' : 'Update Item'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double discrepancy = _computeDiscrepancy();
    final bool hasDiscrepancy = discrepancy > 0.05;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Receipt', style: CartLedgerTypography.sectionHeader),
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: widget.onCancelled,
            child: const Text('Cancel', style: TextStyle(color: CartLedgerColors.inkSecondary)),
          ),
        ],
      ),
      body: _isSaving
          ? const Center(child: CircularProgressIndicator(color: CartLedgerColors.primary))
          : Column(
              children: [
                // Top Discrepancy Banner
                if (hasDiscrepancy)
                  Container(
                    width: double.infinity,
                    color: CartLedgerColors.semanticWarning.withOpacity(0.12),
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: CartLedgerColors.semanticWarning, size: 20.0),
                        const SizedBox(width: 8.0),
                        Expanded(
                          child: Text(
                            'Math discrepancy: ${DisplayUnitFormatter.formatCurrency(discrepancy, widget.receipt.currency)} discrepancy detected. Your amounts remain unchanged.',
                            style: CartLedgerTypography.caption.copyWith(color: CartLedgerColors.semanticWarning, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16.0),
                    children: [
                      // Zoomable Photo Preview Carousel (if files exist)
                      if (_pageSignedUrls.isNotEmpty) ...[
                        SizedBox(
                          height: 180.0,
                          child: ClipRRect(
                            borderRadius: CartLedgerGeometry.cardBorderRadius,
                            child: InteractiveViewer(
                              child: Image.network(
                                _pageSignedUrls[_selectedPageIndex],
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Center(child: Text('Failed to load image')),
                              ),
                            ),
                          ),
                        ),
                        if (_pageSignedUrls.length > 1) ...[
                          const SizedBox(height: 8.0),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_pageSignedUrls.length, (idx) {
                              return GestureDetector(
                                onTap: () => setState(() => _selectedPageIndex = idx),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                                  width: 8.0,
                                  height: 8.0,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _selectedPageIndex == idx ? CartLedgerColors.primary : CartLedgerColors.borderSubtle,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                        const SizedBox(height: 16.0),
                      ],

                      // Header Form Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _merchantController,
                                decoration: const InputDecoration(labelText: 'Merchant Name'),
                              ),
                              const SizedBox(height: 12.0),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _subtotalController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: const InputDecoration(labelText: 'Subtotal (\$)'),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 8.0),
                                  Expanded(
                                    child: TextField(
                                      controller: _taxController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: const InputDecoration(labelText: 'Tax (\$)'),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 8.0),
                                  Expanded(
                                    child: TextField(
                                      controller: _totalController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: const InputDecoration(labelText: 'Grand Total (\$)'),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20.0),

                      // Line Items Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Line Items (${_items.length})', style: CartLedgerTypography.sectionHeader),
                          TextButton.icon(
                            icon: const Icon(Icons.add, size: 18.0),
                            label: const Text('Add Item'),
                            onPressed: () => _showItemEditSheet(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8.0),

                      // Items List
                      ...List.generate(_items.length, (idx) {
                        final item = _items[idx];
                        return LineItemReviewRow(
                          item: item,
                          onEdit: () => _showItemEditSheet(itemToEdit: item, editIndex: idx),
                          onDelete: () {
                            setState(() => _items.removeAt(idx));
                          },
                        );
                      }),
                    ],
                  ),
                ),

                // Bottom Action Bar
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: const BoxDecoration(
                    color: CartLedgerColors.bgSurface,
                    border: Border(top: BorderSide(color: CartLedgerColors.borderSubtle)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48.0),
                            side: const BorderSide(color: CartLedgerColors.borderSubtle),
                          ),
                          onPressed: widget.onSaved, // Save draft
                          child: const Text('Save Draft', style: TextStyle(color: CartLedgerColors.inkPrimary)),
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48.0)),
                          onPressed: _confirmAndSave,
                          child: const Text('Confirm & Save'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
