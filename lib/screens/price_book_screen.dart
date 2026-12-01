// =============================================================================
// CARTLEDGER — SCREEN D: PRICE BOOK & CROSS-STORE COMPARISON
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../models/ledger_models.dart';
import '../services/supabase_service.dart';
import '../custom_code/functions/display_unit_formatter.dart';
import '../components/reusable_components.dart';

class PriceBookScreen extends StatefulWidget {
  const PriceBookScreen({super.key});

  @override
  State<PriceBookScreen> createState() => _PriceBookScreenState();
}

class _PriceBookScreenState extends State<PriceBookScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<PriceBookSummaryModel> _products = [];
  bool _isLoading = true;
  String? _selectedCategory;

  final List<String> _categories = [
    'All', 'Produce', 'Dairy', 'Meat & Seafood', 'Bakery', 'Frozen',
    'Pantry', 'Snacks', 'Beverages', 'Household', 'Personal Care', 'Other'
  ];

  @override
  void initState() {
    super.initState();
    _loadPriceBook();
  }

  Future<void> _loadPriceBook() async {
    setState(() => _isLoading = true);

    try {
      final list = await SupabaseService().searchPriceBook(
        query: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
        category: (_selectedCategory == null || _selectedCategory == 'All') ? null : _selectedCategory,
      );

      if (mounted) {
        setState(() {
          _products = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openProductDetail(PriceBookSummaryModel product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(summary: product),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        title: const Text('Price Book', style: CartLedgerTypography.sectionHeader),
      ),
      body: Column(
        children: [
          // Search Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search products by name or brand...',
                prefixIcon: const Icon(Icons.search, color: CartLedgerColors.inkSecondary),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear, size: 18.0),
                  onPressed: () {
                    _searchController.clear();
                    _loadPriceBook();
                  },
                ),
              ),
              onSubmitted: (_) => _loadPriceBook(),
            ),
          ),

          // Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: _categories.map((cat) {
                final isSelected = (_selectedCategory == null && cat == 'All') || (_selectedCategory == cat);
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: FilterChip(
                    label: Text(cat),
                    selected: isSelected,
                    selectedColor: CartLedgerColors.primarySurface,
                    labelStyle: TextStyle(
                      color: isSelected ? CartLedgerColors.primary : CartLedgerColors.inkPrimary,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedCategory = cat);
                      _loadPriceBook();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12.0),

          // Catalog List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: CartLedgerColors.primary))
                : _products.isEmpty
                    ? const StatePlaceholderView(
                        type: PlaceholderType.empty,
                        title: 'Price Book is Empty',
                        message: 'Products appear here as you confirm receipts, showing what you paid at each store.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        itemCount: _products.length,
                        itemBuilder: (ctx, idx) {
                          final p = _products[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: ProductPriceCard(
                              summary: p,
                              onTap: () => _openProductDetail(p),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// PRODUCT DETAIL SCREEN (STORE COMPARISON & HISTORICAL PRICE HONESTY)
// -----------------------------------------------------------------------------
class ProductDetailScreen extends StatefulWidget {
  final PriceBookSummaryModel summary;

  const ProductDetailScreen({super.key, required this.summary});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  List<StoreComparisonModel> _comparisons = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadComparison();
  }

  Future<void> _loadComparison() async {
    try {
      final list = await SupabaseService().getProductStoreComparison(widget.summary.productId);
      if (mounted) {
        setState(() {
          _comparisons = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        title: Text(widget.summary.displayName, style: CartLedgerTypography.sectionHeader),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: CartLedgerColors.primary))
          : ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // Product Identity Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.summary.displayName, style: CartLedgerTypography.screenTitle.copyWith(fontSize: 20.0)),
                        if (widget.summary.brand != null) ...[
                          const SizedBox(height: 4.0),
                          Text('Brand: ${widget.summary.brand!}', style: CartLedgerTypography.body),
                        ],
                        const SizedBox(height: 4.0),
                        Text('Category: ${widget.summary.category}', style: CartLedgerTypography.caption),
                        const SizedBox(height: 16.0),
                        const Divider(),
                        const SizedBox(height: 12.0),

                        // Metric Strip: Lowest, Average, Highest
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatBlock(
                              'Lowest Paid',
                              DisplayUnitFormatter.formatCurrency(widget.summary.minPrice, 'USD'),
                              CartLedgerColors.semanticSuccess,
                            ),
                            _buildStatBlock(
                              'Average Paid',
                              DisplayUnitFormatter.formatCurrency(widget.summary.avgPrice, 'USD'),
                              CartLedgerColors.inkPrimary,
                            ),
                            _buildStatBlock(
                              'Highest Paid',
                              DisplayUnitFormatter.formatCurrency(widget.summary.maxPrice, 'USD'),
                              CartLedgerColors.semanticWarning,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24.0),

                // Store Comparison Section
                Text('Store Comparison', style: CartLedgerTypography.sectionHeader),
                const SizedBox(height: 4.0),

                // Mandatory Historical Price Honesty Caption (Section 1)
                Text(
                  'Prices you paid, on the dates shown. Not current store prices.',
                  style: CartLedgerTypography.caption.copyWith(fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 12.0),

                Card(
                  child: Column(
                    children: _comparisons.map((c) {
                      return StorePriceComparisonRow(comparison: c);
                    }).toList(),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatBlock(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: CartLedgerTypography.caption),
        const SizedBox(height: 4.0),
        Text(
          value,
          style: CartLedgerTypography.amount.copyWith(fontSize: 18.0, color: color),
        ),
      ],
    );
  }
}
