// =============================================================================
// CARTLEDGER — APP ENTRY POINT
// =============================================================================

import 'package:flutter/material.dart';
import 'services/supabase_service.dart';
import 'services/app_config.dart';
import 'navigation/app_scaffold.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase Client with your live project credentials
  await SupabaseService.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );

  runApp(const CartLedgerMainApp());
}
