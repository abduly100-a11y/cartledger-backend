// =============================================================================
// CARTLEDGER — SCREEN A: AUTH, ONBOARDING & PROFILE SETUP
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../services/supabase_service.dart';
import '../app_state/app_state.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;

  const AuthScreen({super.key, required this.onAuthenticated});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isSignUp = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  Future<void> _submitAuth() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (_isSignUp) {
        final res = await SupabaseService().signUpWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          fullName: _nameController.text.trim(),
        );
        if (res.user != null) {
          _showOnboardingFlow(res.user!.id, _emailController.text.trim());
        }
      } else {
        final res = await SupabaseService().signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
        if (res.user != null) {
          final profile = await SupabaseService().fetchProfile();
          final bool onboarded = profile?['onboarding_completed'] ?? false;

          CartLedgerAppState().setUserSession(
            userId: res.user!.id,
            email: res.user!.email ?? '',
            preferredCurrency: profile?['preferred_currency'] ?? 'USD',
            timezone: profile?['timezone'] ?? 'America/New_York',
            onboardingCompleted: onboarded,
          );

          if (!onboarded) {
            _showOnboardingFlow(res.user!.id, res.user!.email ?? '');
          } else {
            widget.onAuthenticated();
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Authentication failed: $e'), backgroundColor: CartLedgerColors.semanticError),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showOnboardingFlow(String userId, String email) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OnboardingCarouselScreen(
          userId: userId,
          email: email,
          onComplete: widget.onAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Brand Logo
                  Container(
                    width: 56.0,
                    height: 56.0,
                    decoration: BoxDecoration(
                      color: CartLedgerColors.primarySurface,
                      borderRadius: BorderRadius.circular(16.0),
                    ),
                    child: const Icon(Icons.receipt_long, color: CartLedgerColors.primary, size: 32.0),
                  ),
                  const SizedBox(height: 20.0),
                  Text('CartLedger', style: CartLedgerTypography.screenTitle.copyWith(fontSize: 28.0)),
                  const SizedBox(height: 6.0),
                  Text(
                    'Your item-level purchase ledger & personal Price Book.',
                    style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
                  ),
                  const SizedBox(height: 32.0),

                  // Form Fields
                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Full Name'),
                      validator: (val) => (val == null || val.trim().isEmpty) ? 'Please enter your name' : null,
                    ),
                    const SizedBox(height: 16.0),
                  ],

                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email Address'),
                    validator: (val) {
                      if (val == null || !val.contains('@') || !val.contains('.')) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16.0),

                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: CartLedgerColors.inkSecondary),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (val) => (val == null || val.length < 8) ? 'Password must be at least 8 characters' : null,
                  ),
                  const SizedBox(height: 24.0),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48.0)),
                    onPressed: _isLoading ? null : _submitAuth,
                    child: _isLoading
                        ? const SizedBox(height: 20.0, width: 20.0, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.0))
                        : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                  ),
                  const SizedBox(height: 16.0),

                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(
                      _isSignUp ? 'Already have an account? Sign In' : 'New to CartLedger? Create an account',
                      style: const TextStyle(color: CartLedgerColors.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ONBOARDING 3-SLIDE CAROUSEL & PROFILE SETUP
// -----------------------------------------------------------------------------
class OnboardingCarouselScreen extends StatefulWidget {
  final String userId;
  final String email;
  final VoidCallback onComplete;

  const OnboardingCarouselScreen({
    super.key,
    required this.userId,
    required this.email,
    required this.onComplete,
  });

  @override
  State<OnboardingCarouselScreen> createState() => _OnboardingCarouselScreenState();
}

class _OnboardingCarouselScreenState extends State<OnboardingCarouselScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  String _selectedCurrency = 'USD';
  final TextEditingController _nameController = TextEditingController();

  final List<Map<String, String>> _slides = [
    {
      'title': 'Scan every item',
      'subtitle': 'CartLedger extracts line items with AI, preserving exact unit prices, coupons, discounts, and bottle deposits.',
      'icon': 'receipt',
    },
    {
      'title': 'Build your personal Price Book',
      'subtitle': 'Compare what you actually paid across supermarkets and stores. Track rising and falling prices over time.',
      'icon': 'store',
    },
    {
      'title': 'Ask your receipts anything',
      'subtitle': 'Ask natural questions about your grocery and purchase history. Every answer is grounded strictly in confirmed receipts.',
      'icon': 'chat',
    },
  ];

  Future<void> _completeProfile() async {
    try {
      await SupabaseService().updateProfile(
        fullName: _nameController.text.trim().isEmpty ? null : _nameController.text.trim(),
        preferredCurrency: _selectedCurrency,
        timezone: 'America/New_York', // default from device context
        onboardingCompleted: true,
      );

      CartLedgerAppState().setUserSession(
        userId: widget.userId,
        email: widget.email,
        preferredCurrency: _selectedCurrency,
        timezone: 'America/New_York',
        onboardingCompleted: true,
      );

      widget.onComplete();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Setup failed: $e'), backgroundColor: CartLedgerColors.semanticError),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isLastSlide = _currentPage == 3;

    return Scaffold(
      backgroundColor: CartLedgerColors.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Progress Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4.0),
                    width: _currentPage == index ? 24.0 : 8.0,
                    height: 8.0,
                    decoration: BoxDecoration(
                      color: _currentPage == index ? CartLedgerColors.primary : CartLedgerColors.borderSubtle,
                      borderRadius: BorderRadius.circular(4.0),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 32.0),

              // Slide Content
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  children: [
                    ..._slides.map((s) => _buildSlide(s['title']!, s['subtitle']!, s['icon']!)),
                    _buildProfileSetupSlide(),
                  ],
                ),
              ),

              // Bottom Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48.0)),
                onPressed: () {
                  if (isLastSlide) {
                    _completeProfile();
                  } else {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  }
                },
                child: Text(isLastSlide ? 'Get Started' : 'Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlide(String title, String subtitle, String iconName) {
    IconData icon = Icons.receipt_long;
    if (iconName == 'store') icon = Icons.storefront_outlined;
    if (iconName == 'chat') icon = Icons.auto_awesome_outlined;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 96.0,
          height: 96.0,
          decoration: BoxDecoration(
            color: CartLedgerColors.primarySurface,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 48.0, color: CartLedgerColors.primary),
        ),
        const SizedBox(height: 32.0),
        Text(title, style: CartLedgerTypography.screenTitle, textAlign: TextAlign.center),
        const SizedBox(height: 12.0),
        Text(
          subtitle,
          style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildProfileSetupSlide() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('One last step', style: CartLedgerTypography.screenTitle),
        const SizedBox(height: 8.0),
        Text(
          'Choose your preferred ledger currency. Receipts in other currencies will be listed but isolated from your totals.',
          style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
        ),
        const SizedBox(height: 24.0),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Display Name'),
        ),
        const SizedBox(height: 16.0),
        DropdownButtonFormField<String>(
          value: _selectedCurrency,
          decoration: const InputDecoration(labelText: 'Preferred Currency'),
          items: const [
            DropdownMenuItem(value: 'USD', child: Text('USD - United States Dollar (\$)')),
            DropdownMenuItem(value: 'EUR', child: Text('EUR - Euro (€)')),
            DropdownMenuItem(value: 'GBP', child: Text('GBP - British Pound (£)')),
            DropdownMenuItem(value: 'CAD', child: Text('CAD - Canadian Dollar (\$)')),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _selectedCurrency = val);
          },
        ),
      ],
    );
  }
}
