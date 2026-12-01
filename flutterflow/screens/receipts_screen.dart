// =============================================================================
// CARTLEDGER — SCREEN C: RECEIPTS LIST, CAPTURE & REVIEW
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../models/ledger_models.dart';
import '../services/supabase_service.dart';
import '../services/edge_functions_api.dart';
import '../services/app_config.dart';
import '../app_state/app_state.dart';
import '../custom_code/actions/multi_page_capture.dart';
import '../custom_code/actions/pdf_picker_preview.dart';
import '../custom_code/actions/upload_receipt_pages.dart';
import '../custom_code/widgets/receipt_review_canvas.dart';
import '../components/reusable_components.dart';

class ReceiptsScreen extends StatefulWidget {
  final int initialTabIndex; // 0 = All, 1 = Needs Review, 2 = Confirmed

  const ReceiptsScreen({super.key, this.initialTabIndex = 0});

  @override
  State<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends State<ReceiptsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  List<ReceiptModel> _receipts = [];
  bool _isLoading = true;
  String _sortOrder = 'newest';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: widget.initialTabIndex);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _fetchReceipts();
      }
    });
    _fetchReceipts();
  }

  Future<void> _fetchReceipts() async {
    setState(() => _isLoading = true);

    String? statusFilter;
    if (_tabController.index == 1) statusFilter = 'needs_review';
    if (_tabController.index == 2) statusFilter = 'confirmed';

    try {
      final list = await SupabaseService().searchReceipts(
        query: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
        status: statusFilter,
        sort: _sortOrder,
      );

      if (mounted) {
        setState(() {
          _receipts = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openReceiptReview(ReceiptModel receipt) async {
    final client = SupabaseService().client;
    final itemsData = await client.from('items').select().eq('receipt_id', receipt.id);
    final items = (itemsData as List<dynamic>).map((e) => ItemModel.fromJson(e as Map<String, dynamic>)).toList();

    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReceiptReviewCanvas(
          receipt: receipt,
          initialItems: items,
          onSaved: () {
            Navigator.pop(context);
            _fetchReceipts();
          },
          onCancelled: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _showCaptureSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: CartLedgerColors.bgSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16.0))),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Add Receipt', style: CartLedgerTypography.sectionHeader),
                const SizedBox(height: 16.0),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined, color: CartLedgerColors.primary),
                  title: const Text('Take Photo(s)', style: CartLedgerTypography.bodyMedium),
                  subtitle: const Text('Capture multi-page receipts with camera', style: CartLedgerTypography.caption),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleCameraCapture();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, color: CartLedgerColors.primary),
                  title: const Text('Choose from Gallery', style: CartLedgerTypography.bodyMedium),
                  subtitle: const Text('Select multiple receipt images', style: CartLedgerTypography.caption),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleGalleryPick();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined, color: CartLedgerColors.primary),
                  title: const Text('Upload PDF Invoice', style: CartLedgerTypography.bodyMedium),
                  subtitle: const Text('Extract multi-page digital receipts', style: CartLedgerTypography.caption),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handlePdfPick();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note_outlined, color: CartLedgerColors.inkSecondary),
                  title: const Text('Enter Manually', style: CartLedgerTypography.bodyMedium),
                  subtitle: const Text('Manual ledger mode (works without AI key)', style: CartLedgerTypography.caption),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleManualEntry();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleCameraCapture() async {
    final page = await MultiPageCaptureAction.captureFromCamera();
    if (page != null) {
      _showPagePreviewAndUpload([page], 'camera');
    }
  }

  Future<void> _handleGalleryPick() async {
    final pages = await MultiPageCaptureAction.pickFromGallery();
    if (pages.isNotEmpty) {
      _showPagePreviewAndUpload(pages, 'gallery');
    }
  }

  Future<void> _handlePdfPick() async {
    try {
      final pages = await PdfPickerRasterizerAction.pickAndRasterizePdf();
      if (pages.isNotEmpty) {
        _showPagePreviewAndUpload(pages, 'pdf');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF error: $e'), backgroundColor: CartLedgerColors.semanticError),
      );
    }
  }

  Future<void> _handleManualEntry() async {
    final client = SupabaseService().client;
    final res = await client.from('receipts').insert({
      'user_id': SupabaseService().currentUser!.id,
      'merchant_name': 'New Manual Receipt',
      'source': 'manual',
      'extraction_status': 'none',
      'review_status': 'draft',
    }).select().single();

    final receipt = ReceiptModel.fromJson(res);
    _openReceiptReview(receipt);
  }

  void _showPagePreviewAndUpload(List<CapturedReceiptPage> pages, String source) {
    double uploadProgress = 0.0;
    bool isProcessing = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: CartLedgerGeometry.cardBorderRadius),
              title: Text(
                isProcessing ? 'Extracting with Gemini AI...' : 'Uploading ${pages.length} page(s)',
                style: CartLedgerTypography.sectionHeader,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(
                    value: isProcessing ? null : uploadProgress,
                    color: CartLedgerColors.primary,
                  ),
                  const SizedBox(height: 16.0),
                  Text(
                    isProcessing
                        ? 'Parsing line items, units, and verifying math...'
                        : 'Uploading page images to secure storage...',
                    style: CartLedgerTypography.caption,
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    // Execute upload & extraction
    UploadReceiptPagesAction.uploadPagesAndCreateReceipt(
      pages: pages,
      source: source,
      onProgress: (p) => uploadProgress = p,
    ).then((result) async {
      final receiptId = result['receipt_id'] as String;

      final functionsApi = EdgeFunctionsApi(
        functionsBaseUrl: AppConfig.functionsBaseUrl,
      );

      try {
        final extractionData = await functionsApi.processReceipt(receiptId);
        Navigator.pop(context); // close dialog

        final receipt = ReceiptModel.fromJson(extractionData['receipt'] as Map<String, dynamic>);
        _openReceiptReview(receipt);
      } catch (e) {
        Navigator.pop(context); // close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('AI extraction unavailable: $e. You can review manually.'),
            backgroundColor: CartLedgerColors.semanticWarning,
          ),
        );
        _fetchReceipts();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        title: const Text('Receipts', style: CartLedgerTypography.sectionHeader),
        bottom: TabBar(
          controller: _tabController,
          labelColor: CartLedgerColors.primary,
          unselectedLabelColor: CartLedgerColors.inkSecondary,
          indicatorColor: CartLedgerColors.primary,
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Needs Review'),
            Tab(text: 'Confirmed'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search merchant or item...',
                prefixIcon: const Icon(Icons.search, color: CartLedgerColors.inkSecondary),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear, size: 18.0),
                  onPressed: () {
                    _searchController.clear();
                    _fetchReceipts();
                  },
                ),
              ),
              onSubmitted: (_) => _fetchReceipts(),
            ),
          ),

          // Receipts List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: CartLedgerColors.primary))
                : _receipts.isEmpty
                    ? StatePlaceholderView(
                        type: PlaceholderType.empty,
                        title: 'No Receipts Found',
                        message: 'Scan your first receipt to start tracking item-level purchases.',
                        actionLabel: '+ Scan Receipt',
                        onAction: _showCaptureSheet,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        itemCount: _receipts.length,
                        itemBuilder: (ctx, idx) {
                          final receipt = _receipts[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: ReceiptListCard(
                              receipt: receipt,
                              onTap: () => _openReceiptReview(receipt),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: CartLedgerColors.primary,
        foregroundColor: Colors.white,
        onPressed: _showCaptureSheet,
        child: const Icon(Icons.add),
      ),
    );
  }
}
