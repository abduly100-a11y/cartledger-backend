// =============================================================================
// CARTLEDGER — CUSTOM ACTION: SIGNED URL HELPER & AUTO-REFRESH CACHE
// =============================================================================

import '../../services/supabase_service.dart';

class CachedSignedUrl {
  final String url;
  final DateTime expiresAt;

  CachedSignedUrl({required this.url, required this.expiresAt});

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class SignedUrlHelper {
  static final Map<String, CachedSignedUrl> _cache = {};

  /// Retrieves signed URL for object path in 'receipts' bucket, auto-refreshing every 10 mins
  static Future<String> getReceiptSignedUrl(String objectPath) async {
    final cached = _cache[objectPath];
    if (cached != null && !cached.isExpired) {
      return cached.url;
    }

    final client = SupabaseService().client;
    // Request 10 minute expiration (600 seconds)
    final res = await client.storage.from('receipts').createSignedUrl(objectPath, 600);

    // Set TTL to 9 minutes to refresh before edge-expiry
    final expiresAt = DateTime.now().add(const Duration(minutes: 9));
    _cache[objectPath] = CachedSignedUrl(url: res, expiresAt: expiresAt);

    return res;
  }

  /// Bulk resolves signed URLs for all pages of a receipt
  static Future<List<String>> getReceiptPageSignedUrls(List<String> filePaths) async {
    final List<String> urls = [];
    for (final path in filePaths) {
      final url = await getReceiptSignedUrl(path);
      urls.add(url);
    }
    return urls;
  }

  static void clearCache() {
    _cache.clear();
  }
}
