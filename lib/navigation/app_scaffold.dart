// =============================================================================
// CARTLEDGER — MAIN APP SCAFFOLD & 5-TAB BOTTOM NAVIGATION
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../app_state/app_state.dart';
import '../screens/home_analytics_screen.dart';
import '../screens/receipts_screen.dart';
import '../screens/price_book_screen.dart';
import '../screens/ask_receipts_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/auth_onboarding_screen.dart';

class CartLedgerMainApp extends StatefulWidget {
  const CartLedgerMainApp({super.key});

  @override
  State<CartLedgerMainApp> createState() => _CartLedgerMainAppState();
}

class _CartLedgerMainAppState extends State<CartLedgerMainApp> {
  bool _isAuthenticated = false;

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return MaterialApp(
        title: 'CartLedger',
        theme: CartLedgerTheme.lightTheme,
        home: AuthScreen(
          onAuthenticated: () => setState(() => _isAuthenticated = true),
        ),
      );
    }

    return MaterialApp(
      title: 'CartLedger',
      theme: CartLedgerTheme.lightTheme,
      home: CartLedgerAppScaffold(
        onLoggedOut: () => setState(() => _isAuthenticated = false),
      ),
    );
  }
}

class CartLedgerAppScaffold extends StatefulWidget {
  final VoidCallback onLoggedOut;

  const CartLedgerAppScaffold({super.key, required this.onLoggedOut});

  @override
  State<CartLedgerAppScaffold> createState() => _CartLedgerAppScaffoldState();
}

class _CartLedgerAppScaffoldState extends State<CartLedgerAppScaffold> {
  int _currentTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final appState = CartLedgerAppState();

    final List<Widget> screens = [
      HomeScreen(
        onScanReceiptTap: () => setState(() => _currentTabIndex = 1),
        onReviewQueueTap: () => setState(() => _currentTabIndex = 1),
        onReceiptTap: (_) => setState(() => _currentTabIndex = 1),
      ),
      const ReceiptsScreen(),
      const PriceBookScreen(),
      const AskReceiptsScreen(),
      SettingsScreen(onLoggedOut: widget.onLoggedOut),
    ];

    return ListenableBuilder(
      listenable: appState,
      builder: (ctx, _) {
        return Scaffold(
          body: IndexedStack(
            index: _currentTabIndex,
            children: screens,
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _currentTabIndex,
            onTap: (idx) => setState(() => _currentTabIndex = idx),
            type: BottomNavigationBarType.fixed,
            backgroundColor: CartLedgerColors.bgSurface,
            selectedItemColor: CartLedgerColors.primary,
            unselectedItemColor: CartLedgerColors.inkSecondary,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.0),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12.0),
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home_filled),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Badge(
                  isLabelVisible: appState.needsReviewCount > 0,
                  label: Text('${appState.needsReviewCount}'),
                  backgroundColor: CartLedgerColors.semanticWarning,
                  child: const Icon(Icons.receipt_long_outlined),
                ),
                activeIcon: Badge(
                  isLabelVisible: appState.needsReviewCount > 0,
                  label: Text('${appState.needsReviewCount}'),
                  backgroundColor: CartLedgerColors.semanticWarning,
                  child: const Icon(Icons.receipt_long),
                ),
                label: 'Receipts',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.menu_book_outlined),
                activeIcon: Icon(Icons.menu_book),
                label: 'Price Book',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.auto_awesome_outlined),
                activeIcon: Icon(Icons.auto_awesome),
                label: 'Ask AI',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.settings_outlined),
                activeIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}
