// =============================================================================
// CARTLEDGER — SCREEN F: SETTINGS, EXPORT & ACCOUNT MANAGEMENT
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../services/supabase_service.dart';
import '../services/edge_functions_api.dart';
import '../app_state/app_state.dart';
import '../components/reusable_components.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback onLoggedOut;

  const SettingsScreen({super.key, required this.onLoggedOut});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isExporting = false;

  Future<void> _handleExport(String dataset, String format) async {
    setState(() => _isExporting = true);

    final api = EdgeFunctionsApi(
      functionsBaseUrl: 'https://placeholder-project.supabase.co/functions/v1',
    );

    try {
      final res = await api.exportData(
        exportType: dataset,
        format: format,
      );

      final downloadUrl = res['download_url'] as String;
      final rowCount = res['row_count'] as int;

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: CartLedgerGeometry.cardBorderRadius),
            title: const Text('Export Ready', style: CartLedgerTypography.sectionHeader),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Exported $rowCount records to $format format.', style: CartLedgerTypography.body),
                const SizedBox(height: 12.0),
                Text('Download link expires in 15 minutes.', style: CartLedgerTypography.caption),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Downloading from: $downloadUrl')),
                  );
                },
                child: const Text('Download File'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: CartLedgerColors.semanticError),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const ConfirmDialog(
        title: 'Delete My Account',
        message: 'This permanently purges your account, stored receipt images, line items, and product catalog from the database. This action is irreversible.',
        confirmLabel: 'Delete Forever',
        isDestructive: true,
        requireTypedText: 'DELETE',
      ),
    );

    if (confirmed != true) return;

    final api = EdgeFunctionsApi(
      functionsBaseUrl: 'https://placeholder-project.supabase.co/functions/v1',
    );

    try {
      await api.deleteAccount();
      await SupabaseService().signOut();
      CartLedgerAppState().clearSession();
      widget.onLoggedOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deletion halted: $e'),
            backgroundColor: CartLedgerColors.semanticError,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = CartLedgerAppState();

    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: CartLedgerColors.bgSurface,
        elevation: 0,
        title: const Text('Settings', style: CartLedgerTypography.sectionHeader),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Account Section
          Text('Account & Profile', style: CartLedgerTypography.sectionHeader),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Email Address', style: CartLedgerTypography.bodyMedium),
                    subtitle: Text(appState.email ?? 'Not logged in', style: CartLedgerTypography.caption),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Preferred Ledger Currency', style: CartLedgerTypography.bodyMedium),
                    subtitle: Text(appState.preferredCurrency, style: CartLedgerTypography.caption),
                    trailing: const Icon(Icons.chevron_right, color: CartLedgerColors.inkSecondary),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timezone', style: CartLedgerTypography.bodyMedium),
                    subtitle: Text(appState.timezone, style: CartLedgerTypography.caption),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24.0),

          // Export Section
          Text('Export Your Data', style: CartLedgerTypography.sectionHeader),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Export your personal purchase history as RFC 4180 compliant CSV or JSON.',
                    style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
                  ),
                  const SizedBox(height: 16.0),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.file_download_outlined, size: 18.0),
                          label: const Text('Export CSV'),
                          onPressed: _isExporting ? null : () => _handleExport('items', 'csv'),
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.data_object_outlined, size: 18.0),
                          label: const Text('Export JSON'),
                          onPressed: _isExporting ? null : () => _handleExport('items', 'json'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24.0),

          // Inbound Email Forwarding Card
          Text('Receipt Email Forwarding', style: CartLedgerTypography.sectionHeader),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10.0),
                    decoration: BoxDecoration(
                      color: CartLedgerColors.bgCanvas,
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: const Icon(Icons.mark_email_unread_outlined, color: CartLedgerColors.inkSecondary),
                  ),
                  const SizedBox(width: 14.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Inbound Forwarding', style: CartLedgerTypography.bodyMedium),
                        const SizedBox(height: 2.0),
                        Text('Status: Not connected', style: CartLedgerTypography.caption.copyWith(color: CartLedgerColors.semanticWarning)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24.0),

          // Privacy Summary
          Text('Privacy & Data Governance', style: CartLedgerTypography.sectionHeader),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• Your data is completely private and protected by database Row Level Security.\n'
                    '• Receipt images and PDFs are stored in private cloud storage and never made public.\n'
                    '• AI models process receipt images strictly to extract line items and answer your grounded queries.',
                    style: CartLedgerTypography.caption.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32.0),

          // Sign Out & Danger Zone
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48.0),
              side: const BorderSide(color: CartLedgerColors.borderSubtle),
            ),
            onPressed: () async {
              await SupabaseService().signOut();
              CartLedgerAppState().clearSession();
              widget.onLoggedOut();
            },
            child: const Text('Log Out', style: TextStyle(color: CartLedgerColors.inkPrimary)),
          ),
          const SizedBox(height: 16.0),

          TextButton(
            onPressed: _handleDeleteAccount,
            child: const Text(
              'Delete My Account & Purge Data',
              style: TextStyle(color: CartLedgerColors.semanticError, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 40.0),
        ],
      ),
    );
  }
}
