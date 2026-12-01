// =============================================================================
// CARTLEDGER — SUPABASE SERVICE & RPC CLIENT
// =============================================================================
// Package: supabase_flutter (^2.6.0)
// =============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/ledger_models.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize({required String url, required String anonKey}) async {
    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // AUTH
  // ---------------------------------------------------------------------------

  User? get currentUser => client.auth.currentUser;
  Session? get currentSession => client.auth.currentSession;
  String? get currentJwt => client.auth.currentSession?.accessToken;

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return await client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) async {
    await client.auth.resetPasswordForEmail(
      email,
      redirectTo: 'cartledger://reset-callback',
    );
  }

  Future<void> signOut() async {
    await client.auth.signOut();
  }

  // ---------------------------------------------------------------------------
  // PROFILES
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>?> fetchProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    return await client.from('profiles').select().eq('id', uid).maybeSingle();
  }

  Future<void> updateProfile({
    String? fullName,
    String? preferredCurrency,
    String? timezone,
    bool? onboardingCompleted,
  }) async {
    final uid = currentUser?.id;
    if (uid == null) return;
    final updates = <String, dynamic>{};
    if (fullName != null) updates['full_name'] = fullName;
    if (preferredCurrency != null) updates['preferred_currency'] = preferredCurrency;
    if (timezone != null) updates['timezone'] = timezone;
    if (onboardingCompleted != null) updates['onboarding_completed'] = onboardingCompleted;

    if (updates.isNotEmpty) {
      await client.from('profiles').update(updates).eq('id', uid);
    }
  }

  // ---------------------------------------------------------------------------
  // RECEIPTS & CONFIRMATION RPC
  // ---------------------------------------------------------------------------

  Future<List<ReceiptModel>> searchReceipts({
    String? query,
    String? status,
    String? retailer,
    DateTime? start,
    DateTime? end,
    String sort = 'newest',
  }) async {
    final res = await client.rpc('search_receipts', params: {
      'p_query': query,
      'p_status': status,
      'p_retailer': retailer,
      'p_start': start?.toIso8601String().split('T')[0],
      'p_end': end?.toIso8601String().split('T')[0],
      'p_sort': sort,
    });

    final list = res as List<dynamic>? ?? [];
    return list.map((e) => ReceiptModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ReceiptModel> confirmReceipt({
    required String receiptId,
    required Map<String, dynamic> receiptHeader,
    required List<Map<String, dynamic>> items,
  }) async {
    final res = await client.rpc('confirm_receipt', params: {
      'p_receipt_id': receiptId,
      'p_receipt': receiptHeader,
      'p_items': items,
    });

    return ReceiptModel.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteReceipt(String receiptId) async {
    await client.from('receipts').delete().eq('id', receiptId);
  }

  // ---------------------------------------------------------------------------
  // DASHBOARD & ANALYTICS RPCS
  // ---------------------------------------------------------------------------

  Future<DashboardMetricsModel> getDashboardMetrics({
    required DateTime start,
    required DateTime end,
    String granularity = 'month',
  }) async {
    final res = await client.rpc('get_dashboard_metrics', params: {
      'p_start': start.toIso8601String().split('T')[0],
      'p_end': end.toIso8601String().split('T')[0],
      'p_granularity': granularity,
    });

    return DashboardMetricsModel.fromJson(res as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> getPriceMovers({
    required DateTime start,
    required DateTime end,
    int minPurchases = 3,
  }) async {
    final res = await client.rpc('get_price_movers', params: {
      'p_start': start.toIso8601String().split('T')[0],
      'p_end': end.toIso8601String().split('T')[0],
      'p_min_purchases': minPurchases,
    });

    return res as Map<String, dynamic>? ?? {};
  }

  // ---------------------------------------------------------------------------
  // PRICE BOOK RPCS
  // ---------------------------------------------------------------------------

  Future<List<PriceBookSummaryModel>> searchPriceBook({
    String? query,
    String? category,
    String? brand,
    String? retailer,
    DateTime? start,
    DateTime? end,
    double? minPrice,
    double? maxPrice,
  }) async {
    final res = await client.rpc('search_price_book', params: {
      'p_query': query,
      'p_category': category,
      'p_brand': brand,
      'p_retailer': retailer,
      'p_start': start?.toIso8601String().split('T')[0],
      'p_end': end?.toIso8601String().split('T')[0],
      'p_min': minPrice,
      'p_max': maxPrice,
    });

    final list = res as List<dynamic>? ?? [];
    return list.map((e) => PriceBookSummaryModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<StoreComparisonModel>> getProductStoreComparison(String productId) async {
    final res = await client.rpc('get_product_store_comparison', params: {
      'p_product_id': productId,
    });

    final list = res as List<dynamic>? ?? [];
    return list.map((e) => StoreComparisonModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<Map<String, dynamic>>> getProductPriceHistory(String productId) async {
    final res = await client.rpc('get_product_price_history', params: {
      'p_product_id': productId,
    });

    return (res as List<dynamic>? ?? []).map((e) => e as Map<String, dynamic>).toList();
  }

  Future<void> mergeProducts({required String keepId, required String removeId}) async {
    await client.rpc('merge_products', params: {
      'p_keep_id': keepId,
      'p_remove_id': removeId,
    });
  }
}
