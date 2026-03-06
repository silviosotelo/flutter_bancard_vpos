import 'package:flutter/material.dart';

import '../config/bancard_config.dart';
import '../models/bancard_card.dart';
import '../models/bancard_payment_result.dart';
import '../services/bancard_service.dart';
import '../widgets/bancard_webview.dart';

/// Full-page card management for Bancard VPOS 2.0.
///
/// Allows users to view, add, and delete saved cards.
///
/// ```dart
/// await Navigator.push(context, MaterialPageRoute(
///   builder: (_) => BancardCardManagementPage(
///     config: config,
///     userId: 42,
///     userEmail: 'user@email.com',
///     userPhone: '0981000000',
///   ),
/// ));
/// ```
class BancardCardManagementPage extends StatefulWidget {
  /// Bancard configuration.
  final BancardConfig config;

  /// User ID.
  final int userId;

  /// User email (required for card registration).
  final String userEmail;

  /// User phone (required for card registration).
  final String userPhone;

  /// AppBar title.
  final String title;

  /// Creates a new [BancardCardManagementPage].
  const BancardCardManagementPage({
    super.key,
    required this.config,
    required this.userId,
    required this.userEmail,
    required this.userPhone,
    this.title = 'My Cards',
  });

  @override
  State<BancardCardManagementPage> createState() =>
      _BancardCardManagementPageState();
}

enum _CardPageStep { list, addCard }

class _BancardCardManagementPageState
    extends State<BancardCardManagementPage> {
  late final BancardService _service;

  _CardPageStep _step = _CardPageStep.list;
  List<BancardCard> _cards = [];
  bool _loading = true;
  String? _error;
  String? _addCardProcessId;

  @override
  void initState() {
    super.initState();
    _service = BancardService(widget.config);
    _loadCards();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _loadCards() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final cards = await _service.getUserCards(widget.userId);
      if (mounted) {
        setState(() {
          _cards = cards;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _deleteCard(BancardCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Card'),
        content: Text(
          'Remove ${card.brandDisplayName} ending in ${card.last4}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _service.deleteCard(widget.userId, card.aliasToken);
      await _loadCards();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Card deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting card: $e')),
        );
      }
    }
  }

  Future<void> _startAddCard() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final cardId = DateTime.now().millisecondsSinceEpoch;
      final processId = await _service.initCardRegistration(
        cardId: cardId,
        userId: widget.userId,
        userCellPhone: widget.userPhone,
        userEmail: widget.userEmail,
      );
      if (mounted) {
        setState(() {
          _addCardProcessId = processId;
          _step = _CardPageStep.addCard;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _onAddCardResult(BancardPaymentResult result) {
    setState(() {
      _step = _CardPageStep.list;
      _addCardProcessId = null;
    });

    if (result.isSuccess) {
      _loadCards();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Card added successfully')),
        );
      }
    } else if (result.isFailed) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.responseDescription ?? 'Failed to add card',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: _step == _CardPageStep.addCard
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    _step = _CardPageStep.list;
                    _addCardProcessId = null;
                  });
                },
              )
            : null,
      ),
      body: _step == _CardPageStep.addCard
          ? _buildAddCard()
          : _buildCardList(),
      floatingActionButton: _step == _CardPageStep.list && !_loading
          ? FloatingActionButton.extended(
              onPressed: _startAddCard,
              icon: const Icon(Icons.add),
              label: const Text('Add Card'),
            )
          : null,
    );
  }

  Widget _buildCardList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48,
                color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 8),
            Text('Error loading cards'),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _loadCards,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_cards.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.credit_card_off, size: 64,
                color: Theme.of(context).disabledColor),
            const SizedBox(height: 16),
            Text(
              'No saved cards',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Add a card to make future payments faster.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCards,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _cards.length,
        itemBuilder: (context, index) {
          final card = _cards[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: const Icon(Icons.credit_card, size: 36),
              title: Text(
                '${card.brandDisplayName} •••• ${card.last4}',
              ),
              subtitle: Text(
                'Exp: ${card.expirationDate} • ${card.cardType}',
              ),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error),
                onPressed: () => _deleteCard(card),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAddCard() {
    if (_addCardProcessId == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return BancardWebView(
      config: widget.config,
      processId: _addCardProcessId!,
      iframeType: BancardIframeType.cards,
      onResult: _onAddCardResult,
    );
  }
}
