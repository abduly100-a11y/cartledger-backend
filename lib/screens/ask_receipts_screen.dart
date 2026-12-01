// =============================================================================
// CARTLEDGER — SCREEN E: ASK MY RECEIPTS (TAB 4 GROUNDED Q&A)
// =============================================================================

import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../models/ledger_models.dart';
import '../services/supabase_service.dart';
import '../services/edge_functions_api.dart';
import '../services/app_config.dart';
import '../components/reusable_components.dart';

class AskReceiptsScreen extends StatefulWidget {
  const AskReceiptsScreen({super.key});

  @override
  State<AskReceiptsScreen> createState() => _AskReceiptsScreenState();
}

class _AskReceiptsScreenState extends State<AskReceiptsScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _conversationId = '';
  List<ChatMessageModel> _messages = [];
  bool _isLoading = false;
  bool _aiUnconfigured = false;

  final List<String> _starterChips = [
    'How much did I spend on groceries last month?',
    'Which store has been cheapest for milk?',
    'Have egg prices gone up?',
    'What are my 5 most purchased items this year?',
  ];

  @override
  void initState() {
    super.initState();
    _startNewConversation();
  }

  void _startNewConversation() {
    setState(() {
      _conversationId = UniqueKey().toString();
      _messages.clear();
      _aiUnconfigured = false;
    });
  }

  Future<void> _sendMessage(String text) async {
    final query = text.trim();
    if (query.isEmpty) return;

    _inputController.clear();

    final userMessage = ChatMessageModel(
      id: UniqueKey().toString(),
      conversationId: _conversationId,
      role: 'user',
      message: query,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages.add(userMessage);
      _isLoading = true;
    });

    _scrollToBottom();

    final api = EdgeFunctionsApi(
      functionsBaseUrl: AppConfig.functionsBaseUrl,
    );

    try {
      final res = await api.askReceipts(
        conversationId: _conversationId,
        question: query,
      );

      final assistantMessage = ChatMessageModel(
        id: UniqueKey().toString(),
        conversationId: _conversationId,
        role: 'assistant',
        message: res['answer'] as String,
        metadata: res['metadata'] as Map<String, dynamic>? ?? {},
        createdAt: DateTime.now(),
      );

      if (mounted) {
        setState(() {
          _messages.add(assistantMessage);
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } on AiNotConfiguredException {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _aiUnconfigured = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: CartLedgerColors.semanticError),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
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
        title: const Text('Ask My Receipts', style: CartLedgerTypography.sectionHeader),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: CartLedgerColors.inkSecondary),
            tooltip: 'New Conversation',
            onPressed: _startNewConversation,
          ),
        ],
      ),
      body: Column(
        children: [
          // Unconfigured Banner
          if (_aiUnconfigured)
            Container(
              width: double.infinity,
              color: CartLedgerColors.semanticWarning.withOpacity(0.12),
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  const Icon(Icons.tune_outlined, color: CartLedgerColors.semanticWarning, size: 20.0),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      'AI key setup required. Add GEMINI_API_KEY in Supabase secrets to enable natural language answers.',
                      style: CartLedgerTypography.caption.copyWith(color: CartLedgerColors.semanticWarning, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

          // Messages View
          Expanded(
            child: _messages.isEmpty
                ? _buildStarterView()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16.0),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, idx) {
                      final m = _messages[idx];
                      return _buildMessageBubble(m);
                    },
                  ),
          ),

          // Typing Indicator
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16.0,
                    height: 16.0,
                    child: CircularProgressIndicator(strokeWidth: 2.0, color: CartLedgerColors.primary),
                  ),
                  const SizedBox(width: 10.0),
                  Text('Searching your confirmed purchases...', style: CartLedgerTypography.caption),
                ],
              ),
            ),

          // Bottom Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            decoration: const BoxDecoration(
              color: CartLedgerColors.bgSurface,
              border: Border(top: BorderSide(color: CartLedgerColors.borderSubtle)),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      decoration: const InputDecoration(
                        hintText: 'Ask about spending, prices, items...',
                        border: InputBorder.none,
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  IconButton(
                    icon: const Icon(Icons.send_rounded, color: CartLedgerColors.primary),
                    onPressed: () => _sendMessage(_inputController.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarterView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56.0,
              height: 56.0,
              decoration: BoxDecoration(
                color: CartLedgerColors.primarySurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome, color: CartLedgerColors.primary, size: 28.0),
            ),
            const SizedBox(height: 16.0),
            Text('Ask Your Receipts', style: CartLedgerTypography.sectionHeader),
            const SizedBox(height: 6.0),
            Text(
              'Grounded strictly in your confirmed purchases. No guesses, no third-party data.',
              style: CartLedgerTypography.body.copyWith(color: CartLedgerColors.inkSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              alignment: WrapAlignment.center,
              children: _starterChips.map((chipText) {
                return ActionChip(
                  backgroundColor: CartLedgerColors.bgSurface,
                  side: const BorderSide(color: CartLedgerColors.borderSubtle),
                  label: Text(chipText, style: CartLedgerTypography.caption.copyWith(color: CartLedgerColors.inkPrimary)),
                  onPressed: () => _sendMessage(chipText),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessageModel m) {
    final bool isUser = m.role == 'user';

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12.0),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: isUser ? CartLedgerColors.primary : CartLedgerColors.bgSurface,
          borderRadius: BorderRadius.circular(12.0),
          border: isUser ? null : Border.all(color: CartLedgerColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.message,
              style: CartLedgerTypography.body.copyWith(
                color: isUser ? Colors.white : CartLedgerColors.inkPrimary,
              ),
            ),
            if (!isUser && m.metadata.isNotEmpty) ...[
              const SizedBox(height: 8.0),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: CartLedgerColors.bgCanvas,
                  borderRadius: BorderRadius.circular(4.0),
                ),
                child: Text(
                  'Basis: ${m.metadata['record_count'] ?? 0} confirmed purchases (${m.metadata['date_window']?['start'] ?? ''} - ${m.metadata['date_window']?['end'] ?? ''})',
                  style: CartLedgerTypography.caption.copyWith(fontSize: 10.0),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
