import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

/// Step 2/2 of Battle entry: inspect the chosen enemy and pick 1-4 cards from
/// the player's Deck to take into the fight.
class TeamSelectPage extends StatefulWidget {
  const TeamSelectPage({
    super.key,
    required this.mission,
    required this.availableCards,
    this.initialTeam = const [],
    required this.onBack,
    required this.onStartBattle,
    this.embedded = true,
  });

  final DungeonMission mission;
  final List<GameCard> availableCards;
  final List<GameCard> initialTeam;
  final VoidCallback onBack;
  final ValueChanged<List<GameCard>> onStartBattle;
  final bool embedded;

  @override
  State<TeamSelectPage> createState() => _TeamSelectPageState();
}

class _TeamSelectPageState extends State<TeamSelectPage> {
  final List<String> _selectedIds = [];
  String? _limitWarning;

  @override
  void initState() {
    super.initState();
    _syncInitialSelection();
  }

  @override
  void didUpdateWidget(covariant TeamSelectPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final validIds = widget.availableCards.map((c) => c.id).toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));
    if (_selectedIds.isEmpty && widget.availableCards.isNotEmpty) {
      _syncInitialSelection();
    }
  }

  void _syncInitialSelection() {
    _selectedIds.clear();
    final availableById = {
      for (final card in widget.availableCards) card.id: card,
    };

    for (final prev in widget.initialTeam) {
      if (availableById.containsKey(prev.id) &&
          !_selectedIds.contains(prev.id) &&
          _selectedIds.length < 4) {
        _selectedIds.add(prev.id);
      }
    }
    if (_selectedIds.isNotEmpty) return;

    // Auto-pick up to 4 cards: strongest distinct archetypes first, then fill.
    final sorted = List<GameCard>.from(widget.availableCards)
      ..sort((a, b) => b.stats.strength.compareTo(a.stats.strength));

    final seenTypes = <CardType>{};
    for (final card in sorted) {
      if (_selectedIds.length >= 4) break;
      if (seenTypes.add(card.type)) {
        _selectedIds.add(card.id);
      }
    }
    for (final card in sorted) {
      if (_selectedIds.length >= 4) break;
      if (!_selectedIds.contains(card.id)) {
        _selectedIds.add(card.id);
      }
    }
  }

  void _toggleCard(GameCard card) {
    setState(() {
      _limitWarning = null;
      if (_selectedIds.contains(card.id)) {
        _selectedIds.remove(card.id);
      } else if (_selectedIds.length >= 4) {
        _limitWarning = 'Team full (4/4) — tap a selected card to remove.';
      } else {
        _selectedIds.add(card.id);
      }
    });
  }

  List<GameCard> get _selectedCards {
    final byId = {for (final c in widget.availableCards) c.id: c};
    return [
      for (final id in _selectedIds)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  Future<void> _showStartingCharacterPicker(List<GameCard> selected) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: PhotalchemyPixelColors.bgPanel,
        title: const Text(
          'CHOOSE STARTING CHARACTER',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: PhotalchemyPixelColors.goldBright,
          ),
        ),
        content: SingleChildScrollView(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final card in selected)
                SizedBox(
                  width: 108,
                  child: Material(
                    color: PhotalchemyPixelColors.bgDark,
                    shape: Border.all(
                      color: PhotalchemyPixelColors.bgFrameBorder,
                      width: 1.5,
                    ),
                    child: InkWell(
                      key: Key('team_start_with_${card.id}'),
                      onTap: () {
                        final startingTeam = [
                          card,
                          ...selected.where((other) => other.id != card.id),
                        ];
                        Navigator.of(dialogContext).pop();
                        widget.onStartBattle(startingTeam);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PhotalchemyCardFrame(
                              type: card.type,
                              rarity: card.rarity,
                              width: 68,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              PhotalchemyCharacter.forType(card.type)
                                  .title
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'STR ${card.stats.strength}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9,
                                color: Color(0xFFD9D0E8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedCards;
    final rarityColor =
        PhotalchemyRarityStyle.forRarity(widget.mission.enemyRarity)
            .accentColor;

    final content = Container(
      color: PhotalchemyPixelColors.bgDark,
      padding: const EdgeInsets.all(6),
      child: Container(
        decoration: BoxDecoration(
          color: PhotalchemyPixelColors.bgDark,
          border: Border.all(
            color: PhotalchemyPixelColors.bgFrameBorder,
            width: 2,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: PixelBitmapText(
                'SELECT TEAM',
                color: PhotalchemyPixelColors.goldBright,
                pixelSize: 2.4,
                letterSpacingPixels: 1,
                outlineColor: PhotalchemyPixelColors.goldDark,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'STEP 2/2 · CHOOSE 1–4 CARDS',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB5A9CC),
                  ),
                ),
                Text(
                  '${selected.length}/4 SELECTED',
                  key: const Key('team_selected_count'),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: selected.isEmpty
                        ? PhotalchemyPixelColors.quitRed
                        : PhotalchemyPixelColors.greenPotion,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Selected Enemy Preview Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: PhotalchemyPixelColors.bgPanel,
                border: Border.all(color: rarityColor, width: 1.5),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: PhotalchemyCardFrame(
                      type: widget.mission.enemySignatureType,
                      rarity: widget.mission.enemyRarity,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VS ${widget.mission.enemyName.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'STAGE ${widget.mission.stageNumber} · ${widget.mission.difficulty} · HP ${widget.mission.enemyMaxHp}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            color: rarityColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // 4-Slot Active Squad Strip
            SizedBox(
              height: 58,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (slotIdx) {
                  final card =
                      slotIdx < selected.length ? selected[slotIdx] : null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: SizedBox(
                      width: 38,
                      child: card != null
                          ? PhotalchemyCardFrame(
                              type: card.type,
                              rarity: card.rarity,
                              isHighlighted: true,
                              onTap: () => _toggleCard(card),
                            )
                          : const PhotalchemyEmptyCardSlot(),
                    ),
                  );
                }),
              ),
            ),

            if (_limitWarning != null) ...[
              const SizedBox(height: 4),
              Text(
                _limitWarning!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9.5,
                  color: PhotalchemyPixelColors.goldBright,
                ),
              ),
            ],

            const SizedBox(height: 6),

            // Available Deck Cards Grid
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 64 / 96,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: widget.availableCards.length,
                itemBuilder: (context, index) {
                  final card = widget.availableCards[index];
                  final isSelected = _selectedIds.contains(card.id);
                  final slotNum = _selectedIds.indexOf(card.id) + 1;
                  final character = PhotalchemyCharacter.forType(card.type);
                  return PhotalchemyCardFrame(
                    key: Key('team_card_${card.id}'),
                    type: card.type,
                    rarity: card.rarity,
                    isHighlighted: isSelected,
                    onTap: () => _toggleCard(card),
                    bottomPlateChild: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${character.title.toUpperCase()} ${card.stats.strength}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: character.accentColor,
                              ),
                            ),
                          ),
                        ),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isSelected ? 'SLOT #$slotNum' : card.id,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 8,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? PhotalchemyPixelColors.goldBright
                                    : const Color(0xFFD9D0E8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            // Back + Start Battle Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PixelBevelButton(
                  key: const Key('team_select_back_button'),
                  label: 'BACK',
                  fillColor: PhotalchemyPixelColors.gearBg,
                  edgeColor: PhotalchemyPixelColors.gearShadow,
                  width: 110,
                  height: 32,
                  pixelSize: 1.5,
                  onPressed: widget.onBack,
                ),
                const SizedBox(width: 12),
                Opacity(
                  opacity: selected.isEmpty ? 0.45 : 1.0,
                  child: IgnorePointer(
                    ignoring: selected.isEmpty,
                    child: PixelBevelButton(
                      key: const Key('team_start_battle_button'),
                      label: 'START BATTLE',
                      fillColor: PhotalchemyPixelColors.playGold,
                      edgeColor: PhotalchemyPixelColors.playGoldEdge,
                      width: 158,
                      height: 32,
                      pixelSize: 1.5,
                      onPressed: () => _showStartingCharacterPicker(selected),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: PhotalchemyPixelColors.bgDark,
      body: SafeArea(child: content),
    );
  }
}
