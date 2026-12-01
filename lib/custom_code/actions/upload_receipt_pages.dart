// =============================================================================
// CARTLEDGER — CUSTOM ACTION: UPLOAD RECEIPT PAGES WITH PROGRESS
// =============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/supabase_service.dart';
import 'multi_page_capture.dart';

class UploadReceiptPagesAction {
  /// Uploads ordered receipt pages into Supabase Storage and creates initial draft receipt
  static Future<Map<String, dynamic>> uploadPagesAndCreateReceipt({
    required List<CapturedReceiptPage> pages,
    required String source, // camera | gallery | pdf
    Function(double progress)? onProgress,
  }) async {
    final client = SupabaseService().client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw Exception('Unauthenticated: User session missing');
    }

    if (pages.isEmpty) {
      throw Exception('No pages to upload');
    }

    final String receiptId = client.from('receipts').select('id').limit(0).toString().isNotEmpty 
        ? SupabaseService().client.auth.currentUser!.id // placeholder uuid generation
        : DateTime.now().millisecondsSinceEpoch.toString();

    // Generate UUID for receipt
    final insertRes = await client.from('receipts').insert({
      'user_id': user.id,
      'source': source,
      'extraction_status': 'queued',
      'review_status': 'draft',
      'merchant_name': 'Processing receipt...',
    }).select('id').single();

    final String realReceiptId = insertRes['id'] as String;
    final List<String> filePaths = [];
    final int totalPages = pages.length;

    for (int i = 0; i < totalPages; i++) {
      final page = pages[i];
      final String objectPath = '${user.id}/$realReceiptId/$i.jpg';

      await client.storage.from('receipts').uploadBinary(
        objectPath,
        page.bytes,
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
      );

      filePaths.add(objectPath);

      if (onProgress != null) {
        onProgress((i + 1) / totalPages);
      }
    }

    // Update receipt with ordered file paths
    await client.from('receipts').update({
      'file_paths': filePaths,
    }).eq('id', realReceiptId);

    return {
      'receipt_id': realReceiptId,
      'file_paths': filePaths,
    };
  }
}
