import 'package:flutter/material.dart';

import '../config/bancard_config.dart';
import '../models/bancard_card.dart';
import '../services/bancard_service.dart';

/// A reusable widget that displays a list of saved cards and allows
/// the user to select one or add a new card.
///
/// ```dart
/// BancardCardSelector(
///   config: config,
///   userId: 42,
///   selectedCard: _selectedCard,
///   onCardSelected: (card) => setState(() => _selectedCard = card),
///   onAddNewCard: () => _openCardRegistration(),
/// )
/// ```
class BancardCardSelector extends StatefulWidget {
  /// Bancard configuration.
  final BancardConfig config;

  /// User ID to fetch saved cards for.
  final int userId;

  /// Currently selected card, if any.
  final BancardCard? selectedCard;

  /// Callback when a card is selected.
  final ValueChanged<BancardCard?> onCardSelected;

  /// Callback when "Add new card" is tapped.
  final VoidCallback? onAddNewCard;

  /// Optional label for the "Add new card" button.
  final String addNewCardLabel;

  /// Optional label for the "No saved cards" message.
  final String noCardsLabel;

  /// Optional custom builder for card list items.
  final Widget Function(BancardCard card, bool isSelected)? cardBuilder;

  /// Creates a new [BancardCardSelector].
  const BancardCardSelector({
    super.key,
    required this.config,
    required this.userId,
    required this.onCardSelected,
    this.selectedCard,
    this.onAddNewCard,
    this.addNewCardLabel = 'Add new card',
    this.noCardsLabel = 'No saved cards',
    this.cardBuilder,
  });

  @override
  State<BancardCardSelector> createState() => _BancardCardSelectorState();
}

class _BancardCardSelectorState extends State<BancardCardSelector> {
  List<BancardCard>? _cards;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final service = BancardService(widget.config);
      final cards = await service.getUserCards(widget.userId);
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
          _cards = [];
        });
      }
    }
  }

  /// Returns the brand icon for a card.
  IconData _brandIcon(String brand) => switch (brand.toLowerCase()) {
        'visa' => Icons.credit_card,
        'mastercard' => Icons.credit_card,
        'amex' || 'american_express' => Icons.credit_card,
        _ => Icons.credit_card,
      };

  Widget _buildDefaultCard(BancardCard card, bool isSelected) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(
          color: isSelected ? theme.colorScheme.primary : theme.dividerColor,
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
        color: isSelected
            ? theme.colorScheme.primary.withOpacity(0.05)
            : theme.cardColor,
      ),
      child: ListTile(
        leading: Icon(
          _brandIcon(card.brand),
          color: isSelected
              ? theme.colorScheme.primary
              : theme.iconTheme.color,
        ),
        title: Text(
          '${card.brandDisplayName} •••• ${card.last4}',
          style: theme.textTheme.bodyLarge,
        ),
        subtitle: Text(
          'Exp: ${card.expirationDate} • ${card.cardType}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: isSelected
            ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
            : null,
        onTap: () => widget.onCardSelected(card),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null && (_cards == null || _cards!.isEmpty)) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 8),
            Text('Error loading cards', style: theme.textTheme.bodyLarge),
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

    final cards = _cards ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cards.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              widget.noCardsLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodySmall?.color,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ...cards.map((card) {
          final isSelected = widget.selectedCard == card;
          return widget.cardBuilder?.call(card, isSelected) ??
              _buildDefaultCard(card, isSelected);
        }),
        if (widget.onAddNewCard != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: widget.onAddNewCard,
            icon: const Icon(Icons.add),
            label: Text(widget.addNewCardLabel),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
