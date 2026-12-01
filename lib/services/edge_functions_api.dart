// =============================================================================
// CARTLEDGER — EDGE FUNCTIONS API CLIENT
// =============================================================================
// Package: http (^1.2.2)
// =============================================================================

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'supabase_service.dart';

class EdgeFunctionsApi {
  final String functionsBaseUrl;

  EdgeFunctionsApi({required this.functionsBaseUrl});

  Map<String, String> _buildHeaders() {
    final jwt = SupabaseService().currentJwt;
    if (jwt == null) {
      throw Exception('Unauthenticated: User session token is missing');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $jwt',
    };
  }

  // ---------------------------------------------------------------------------
  // PROCESS-RECEIPT
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> processReceipt(String receiptId) async {
    final url = Uri.parse('$functionsBaseUrl/process-receipt');
    final response = await http.post(
      url,
      headers: _buildHeaders(),
      body: jsonEncode({'receipt_id': receiptId}),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 503 && data['error']?['code'] == 'AI_NOT_CONFIGURED') {
      throw AiNotConfiguredException(data['error']['message'] as String? ?? 'AI service is not configured');
    }

    if (response.statusCode != 200) {
      throw Exception(data['error']?['message'] ?? 'Failed to extract receipt');
    }

    return data;
  }

  // ---------------------------------------------------------------------------
  // ASK-RECEIPTS
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> askReceipts({
    required String conversationId,
    required String question,
  }) async {
    final url = Uri.parse('$functionsBaseUrl/ask-receipts');
    final response = await http.post(
      url,
      headers: _buildHeaders(),
      body: jsonEncode({
        'conversation_id': conversationId,
        'question': question,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 503 && data['error']?['code'] == 'AI_NOT_CONFIGURED') {
      throw AiNotConfiguredException('Ask My Receipts requires an AI key configured in settings');
    }

    if (response.statusCode != 200) {
      throw Exception(data['error']?['message'] ?? 'Failed to answer question');
    }

    return data;
  }

  // ---------------------------------------------------------------------------
  // EXPORT-DATA
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> exportData({
    required String exportType, // receipts | items | products | summary
    String format = 'csv',      // csv | json
    String? start,
    String? end,
    String? category,
    String? merchant,
  }) async {
    final url = Uri.parse('$functionsBaseUrl/export-data');
    final response = await http.post(
      url,
      headers: _buildHeaders(),
      body: jsonEncode({
        'export_type': exportType,
        'format': format,
        if (start != null) 'start': start,
        if (end != null) 'end': end,
        if (category != null) 'category': category,
        if (merchant != null) 'merchant': merchant,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error']?['message'] ?? 'Export failed');
    }

    return data;
  }

  // ---------------------------------------------------------------------------
  // DELETE-ACCOUNT
  // ---------------------------------------------------------------------------
  Future<void> deleteAccount() async {
    final url = Uri.parse('$functionsBaseUrl/delete-account');
    final response = await http.post(
      url,
      headers: _buildHeaders(),
      body: jsonEncode({'confirm': 'DELETE'}),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error']?['message'] ?? 'Failed to delete account');
    }
  }
}

class AiNotConfiguredException implements Exception {
  final String message;
  AiNotConfiguredException(this.message);
  @override
  String toString() => message;
}
