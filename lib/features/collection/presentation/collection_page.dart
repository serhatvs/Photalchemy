import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/async_state_view.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class CollectionPage extends StatefulWidget {
  const CollectionPage({
    super.key,
    this.cards,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.onDeleteCard,
  });

  final List<GameCard>? cards;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final Future<void> Function(String cardId)? onDeleteCard;

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  CardType? _selectedFilter;

  Color _rarityColor(CardRarity rarity) =>
      PhotalchemyRarityStyle.forRarity(rarity).accentColor;

  Future<void> _showCardInspector(GameCard card) async {
    final character = PhotalchemyCharacter.forType(card.type);
    final rarityColor = _rarityColor(card.rarity);
    final canDismantle =
        widget.onDeleteCard != null && card.id != 'starter-ember';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('card_detail_dialog'),
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: rarityColor, width: 2),
          ),
          title: Row(
            children: [
              Image.asset(
                character.iconAsset,
                width: 22,
                height: 22,
                filterQuality: FilterQuality.none,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  character.title.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: character.accentColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: rarityColor.withAlpha(35),
                  border: Border.all(color: rarityColor, width: 1),
                ),
                child: Text(
                  card.rarity.name.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: rarityColor,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PhotalchemyCardFrame(
                type: card.type,
                rarity: card.rarity,
                width: 136,
                isHighlighted: card.rarity == CardRarity.epic,
                bottomPlateChild: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'STR ${card.stats.strength}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _InspectorRow(
                label: 'ARCHETYPE',
                value: card.type.name.toUpperCase(),
                valueColor: character.accentColor,
              ),
              const SizedBox(height: 4),
              _InspectorRow(
                label: 'STRENGTH',
                value: '${card.stats.strength} / 10',
                valueColor: Colors.white,
              ),
              const SizedBox(height: 4),
              _InspectorRow(
                label: 'CARD ID',
                value: card.id,
                valueColor: const Color(0xFFD9D0E8),
              ),
              const SizedBox(height: 4),
              _InspectorRow(
                label: 'ENGINE',
                value: card.generationVersion,
                valueColor: const Color(0xFFB5A9CC),
              ),
            ],
          ),
          actions: [
            if (canDismantle)
              TextButton.icon(
                key: const Key('delete_card_button'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFF8C8C),
                ),
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await widget.onDeleteCard!(card.id);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text(
                  'DISMANTLE',
                  style: TextStyle(fontFamily: 'monospace'),
                ),
              ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'CLOSE',
                style: TextStyle(fontFamily: 'monospace'),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return const LoadingStateView(message: 'Loading your cards...');
    }

    if (widget.errorMessage != null) {
      return ErrorStateView(
        message: widget.errorMessage!,
        onRetry: widget.onRetry,
        retryLabel: 'Try Again',
      );
    }

    final cardList = widget.cards ?? const [];
    if (cardList.isEmpty) {
      return const EmptyStateView(
        icon: Icons.style_outlined,
        title: 'No cards in collection yet',
        message:
            'Capture photos in Explore to extract colors and generate unique battle cards.',
      );
    }

    final filtered = _selectedFilter == null
        ? cardList
        : cardList.where((c) => c.type == _selectedFilter).toList();
    final emptySlotCount = _selectedFilter == null && filtered.length < 6
        ? 6 - filtered.length
        : 0;
    final totalGridCount = filtered.length + emptySlotCount;

    return Container(
      color: PhotalchemyPixelColors.bgDark,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Text(
              'ALCHEMIST DECK ${cardList.length}/12 CARDS',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                color: PhotalchemyPixelColors.goldBright,
              ),
            ),
          ),

          // Archetype Filter Bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                _FilterPill(
                  key: const Key('deck_filter_all'),
                  label: 'All (${cardList.length})',
                  selected: _selectedFilter == null,
                  accentColor: PhotalchemyPixelColors.goldBright,
                  onTap: () => setState(() => _selectedFilter = null),
                ),
                for (final type in CardType.values) ...[
                  const SizedBox(width: 6),
                  _FilterPill(
                    key: Key('deck_filter_${type.name}'),
                    label:
                        '${type.name[0].toUpperCase()}${type.name.substring(1)}',
                    selected: _selectedFilter == type,
                    accentColor: PhotalchemyCharacter.forType(type).accentColor,
                    onTap: () => setState(() => _selectedFilter = type),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No ${_selectedFilter!.name.toUpperCase()} cards yet.',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Color(0xFFB5A9CC),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 64 / 96,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: totalGridCount,
                    itemBuilder: (context, index) {
                      if (index >= filtered.length) {
                        return PhotalchemyEmptyCardSlot(
                          borderColor: index.isEven
                              ? const Color(0xFF6B2C91)
                              : const Color(0xFF7B859E),
                        );
                      }
                      final card = filtered[index];
                      return _GameCardTile(
                        card: card,
                        rarityColor: _rarityColor(card.rarity),
                        onTap: () => _showCardInspector(card),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withAlpha(45)
              : PhotalchemyPixelColors.bgPanel,
          border: Border.all(
            color:
                selected ? accentColor : PhotalchemyPixelColors.bgFrameBorder,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: selected ? accentColor : const Color(0xFFB5A9CC),
          ),
        ),
      ),
    );
  }
}

class _InspectorRow extends StatelessWidget {
  const _InspectorRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            color: Color(0xFFB5A9CC),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _GameCardTile extends StatelessWidget {
  const _GameCardTile({
    required this.card,
    required this.rarityColor,
    required this.onTap,
  });

  final GameCard card;
  final Color rarityColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final character = PhotalchemyCharacter.forType(card.type);
    return PhotalchemyCardFrame(
      type: card.type,
      rarity: card.rarity,
      isHighlighted: card.rarity == CardRarity.epic,
      onTap: onTap,
      bottomPlateChild: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      card.type.name.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        fontSize: 9.5,
                        color: character.accentColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(
                      color: character.accentColor.withAlpha(45),
                      border:
                          Border.all(color: character.accentColor, width: 1),
                    ),
                    child: Text(
                      'STR ${card.stats.strength}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Flexible(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    card.id,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 8.5,
                      color: Color(0xFFD9D0E8),
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    card.rarity.name.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                      color: rarityColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
