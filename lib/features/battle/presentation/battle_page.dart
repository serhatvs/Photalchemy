import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/battle/domain/battle_engine.dart';
import 'package:photalchemy/features/battle/domain/card_skill.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class BattlePage extends StatefulWidget {
  const BattlePage({
    super.key,
    this.enemyName = 'Enemy Alchemist',
    this.enemyCardType = CardType.attack,
    this.enemyRarity = CardRarity.common,
    this.playerActionRarities = const {},
    this.actionRaritiesById = const {},
    this.enemyTeamCards = const [],
    this.enemyTeamCombatants = const {},
    this.activeEnemyCardIndex = 0,
    this.teamCards = const [],
    this.teamCombatants = const {},
    this.activeCardIndex = 0,
    this.activeCardSkills = const [],
    this.attackCooldown = 0,
    this.defendCooldown = 0,
    this.specialCooldown = 0,
    this.onSelectTeamCard,
    this.onSkillSelected,
    this.enemyHp = 10,
    this.maxEnemyHp = 10,
    this.enemyShield = 0,
    this.isEnemyStunned = false,
    this.playerHp = 10,
    this.maxPlayerHp = 10,
    this.playerShield = 0,
    this.isPlayerStunned = false,
    this.isActiveCardDefeated = false,
    this.turnNumber = 1,
    this.isResolvingTurn = false,
    this.isGameOver = false,
    this.winner,
    this.lastTurnSummary,
    this.legalActions = const [],
    this.onActionSelected,
    this.onResetBattle,
    this.onChangeMission,
  });

  final String enemyName;
  final CardType enemyCardType;
  final CardRarity enemyRarity;
  final Map<CardType, CardRarity> playerActionRarities;
  final Map<String, CardRarity> actionRaritiesById;
  final List<GameCard> enemyTeamCards;
  final Map<String, BattleCombatant> enemyTeamCombatants;
  final int activeEnemyCardIndex;
  final List<GameCard> teamCards;
  final Map<String, BattleCombatant> teamCombatants;
  final int activeCardIndex;
  final List<BattleCardSkill> activeCardSkills;
  final int attackCooldown;
  final int defendCooldown;
  final int specialCooldown;
  final Future<void> Function(int)? onSelectTeamCard;
  final ValueChanged<BattleCardSkill>? onSkillSelected;
  final int enemyHp;
  final int maxEnemyHp;
  final int enemyShield;
  final bool isEnemyStunned;
  final int playerHp;
  final int maxPlayerHp;
  final int playerShield;
  final bool isPlayerStunned;
  final bool isActiveCardDefeated;
  final int turnNumber;
  final bool isResolvingTurn;
  final bool isGameOver;
  final CombatantSide? winner;
  final String? lastTurnSummary;
  final List<LegalEnemyAction> legalActions;
  final ValueChanged<LegalEnemyAction>? onActionSelected;
  final VoidCallback? onResetBattle;
  final VoidCallback? onChangeMission;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> {
  String? _activeActionId;
  CardType _activePlayerType = CardType.defense;
  bool _isSwitchingCard = false;

  @override
  void initState() {
    super.initState();
    _syncDefaultSelection();
  }

  @override
  void didUpdateWidget(covariant BattlePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final idsChanged = widget.legalActions.map((a) => a.id).join(',') !=
        oldWidget.legalActions.map((a) => a.id).join(',');
    if ((widget.turnNumber == 1 && oldWidget.turnNumber != 1) || idsChanged) {
      _syncDefaultSelection();
      _isSwitchingCard = false;
    }
    if (widget.activeCardIndex != oldWidget.activeCardIndex) {
      _isSwitchingCard = false;
    }
    if (widget.isGameOver && !oldWidget.isGameOver) {
      _isSwitchingCard = false;
    }
  }

  void _syncDefaultSelection() {
    if (widget.legalActions.isNotEmpty) {
      _activeActionId = widget.legalActions.first.id;
      _activePlayerType = widget.legalActions.first.cardType;
    } else {
      _activeActionId = null;
      _activePlayerType = CardType.defense;
    }
  }

  CardRarity _rarityForAction(LegalEnemyAction action) =>
      widget.actionRaritiesById[action.id] ??
      widget.playerActionRarities[action.cardType] ??
      CardRarity.common;

  void _handleCardTap(LegalEnemyAction action) {
    setState(() {
      _activeActionId = action.id;
      _activePlayerType = action.cardType;
    });
    widget.onActionSelected?.call(action);
  }

  @override
  Widget build(BuildContext context) {
    final enemyRatio = widget.maxEnemyHp > 0
        ? (widget.enemyHp / widget.maxEnemyHp).clamp(0.0, 1.0)
        : 0.0;
    final playerRatio = widget.maxPlayerHp > 0
        ? (widget.playerHp / widget.maxPlayerHp).clamp(0.0, 1.0)
        : 0.0;
    final hasTeamSkills =
        widget.teamCards.isNotEmpty && widget.activeCardSkills.length == 3;
    final safeCardIndex = hasTeamSkills
        ? widget.activeCardIndex.clamp(0, widget.teamCards.length - 1)
        : 0;
    final activeTeamCard =
        hasTeamSkills ? widget.teamCards[safeCardIndex] : null;

    final activeAction = widget.legalActions
        .where((a) => a.id == _activeActionId)
        .cast<LegalEnemyAction?>()
        .firstWhere((_) => true, orElse: () => null);
    final duelPlayerType =
        activeTeamCard?.type ?? activeAction?.cardType ?? _activePlayerType;
    final duelPlayerRarity = activeTeamCard?.rarity ??
        (activeAction != null
            ? _rarityForAction(activeAction)
            : (widget.playerActionRarities[_activePlayerType] ??
                CardRarity.common));

    return Container(
      color: PhotalchemyPixelColors.bgDark,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Enemy Status Panel
          _CombatantStatusBar(
            iconAsset: 'assets/icons/icon_cauldron.png',
            name: widget.enemyName,
            hp: widget.enemyHp,
            maxHp: widget.maxEnemyHp,
            shield: widget.enemyShield,
            ratio: enemyRatio,
            barColor: const Color(0xFFD83A3A),
            isStunned: widget.isEnemyStunned,
            trailingText: 'Turn ${widget.turnNumber}',
          ),

          const SizedBox(height: 8),

          // Center Battle Arena Box
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1328),
                border: Border.all(
                  color: PhotalchemyPixelColors.bgFrameBorder,
                  width: 2,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final arenaH = constraints.maxHeight;
                  final enemyBackW = (arenaH * 0.14).clamp(24.0, 44.0);
                  final duelCardW = (arenaH * 0.28).clamp(38.0, 84.0);

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.enemyTeamCards.isEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            4,
                            (index) => SizedBox(
                              width: enemyBackW,
                              child: const PhotalchemyCardBack(),
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            widget.enemyTeamCards.length,
                            (index) {
                              final card = widget.enemyTeamCards[index];
                              final combatant =
                                  widget.enemyTeamCombatants[card.id];
                              final isDefeated = combatant?.isDefeated ?? false;
                              return Flexible(
                                child: Opacity(
                                  opacity: isDefeated ? 0.4 : 1,
                                  child: SizedBox(
                                    width: 66,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: enemyBackW,
                                          child: PhotalchemyCardFrame(
                                            key: Key(
                                              'battle_enemy_card_$index',
                                            ),
                                            type: card.type,
                                            rarity: card.rarity,
                                            isHighlighted: index ==
                                                widget.activeEnemyCardIndex,
                                          ),
                                        ),
                                        Text(
                                          isDefeated
                                              ? 'KO'
                                              : '${combatant?.hp ?? widget.maxEnemyHp}/${combatant?.maxHp ?? widget.maxEnemyHp}',
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 8,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFD9D0E8),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                      // Active Duel Stage / Turn Resolution / Outcome
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: widget.isResolvingTurn
                                ? const Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircularProgressIndicator(),
                                      SizedBox(height: 6),
                                      Text(
                                        'Resolving combat turn...',
                                        style: TextStyle(
                                          color: Color(0xFFD9D0E8),
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: duelCardW,
                                        child: PhotalchemyCardFrame(
                                          type: duelPlayerType,
                                          rarity: duelPlayerRarity,
                                          bottomPlateChild: activeTeamCard ==
                                                  null
                                              ? null
                                              : Center(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      '${PhotalchemyCharacter.forType(activeTeamCard.type).title.toUpperCase()} · STR ${activeTeamCard.stats.strength}',
                                                      style: const TextStyle(
                                                        fontFamily: 'monospace',
                                                        fontSize: 8,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          widget.isGameOver
                                              ? (widget.winner ==
                                                      CombatantSide.player
                                                  ? 'VICTORY'
                                                  : widget.winner ==
                                                          CombatantSide.enemy
                                                      ? 'DEFEAT'
                                                      : 'DRAW')
                                              : 'VS',
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w900,
                                            fontSize: 18,
                                            letterSpacing: 1.5,
                                            color: PhotalchemyPixelColors
                                                .goldBright,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: duelCardW,
                                        child: PhotalchemyCardFrame(
                                          type: widget.enemyCardType,
                                          rarity: widget.enemyRarity,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),

                      // Turn Log / Arena Subtitle
                      Text(
                        widget.lastTurnSummary ??
                            (hasTeamSkills
                                ? 'Active: ${PhotalchemyCharacter.forType(activeTeamCard!.type).title.toUpperCase()} (${activeTeamCard.id}) — pick a skill or swap cards'
                                : 'Select one of your 4 alchemist characters below'),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          color: Color(0xFFB5A9CC),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Playable RPG Skill Menu / 4-Card Switcher / Game Over Reset
          if (widget.isGameOver && widget.onResetBattle != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Center(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: widget.onResetBattle,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Play Again'),
                    ),
                    if (widget.onChangeMission != null)
                      OutlinedButton.icon(
                        key: const Key('battle_change_mission_button'),
                        onPressed: widget.onChangeMission,
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('Change Enemy'),
                      ),
                  ],
                ),
              ),
            )
          else if (hasTeamSkills && _isSwitchingCard)
            _buildCardSwitcherPanel(safeCardIndex)
          else if (hasTeamSkills)
            _buildSkillCommandGrid(
              widget.activeCardSkills,
              activeTeamCard!,
              safeCardIndex,
            )
          else if (widget.legalActions.isEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.tonalIcon(
                  onPressed: widget.isResolvingTurn ? null : () {},
                  icon: const Icon(Icons.flash_on),
                  label: const Text('Attack (4)'),
                ),
                FilledButton.tonalIcon(
                  onPressed: widget.isResolvingTurn ? null : () {},
                  icon: const Icon(Icons.shield),
                  label: const Text('Defend (3)'),
                ),
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: widget.legalActions.map((action) {
                final character = PhotalchemyCharacter.forType(action.cardType);
                final isSelected = _activeActionId != null
                    ? action.id == _activeActionId
                    : action.cardType == _activePlayerType;
                return Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 82),
                      child: PhotalchemyCardFrame(
                        type: action.cardType,
                        rarity: _rarityForAction(action),
                        isHighlighted: isSelected,
                        onTap: widget.isResolvingTurn
                            ? null
                            : () => _handleCardTap(action),
                        bottomPlateChild: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  character.title.toUpperCase(),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: character.accentColor,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${action.id} (${action.strength})',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 8),

          // Bottom Player Status Panel
          _CombatantStatusBar(
            iconAsset: 'assets/icons/icon_potion_red.png',
            name: 'Player',
            hp: widget.playerHp,
            maxHp: widget.maxPlayerHp,
            shield: widget.playerShield,
            ratio: playerRatio,
            barColor: const Color(0xFF44CA5E),
            isStunned: widget.isPlayerStunned,
          ),
        ],
      ),
    );
  }

  Widget _buildSkillCommandGrid(
    List<BattleCardSkill> skills,
    GameCard activeCard,
    int activeIndex,
  ) {
    final attackSkill = skills[0];
    final defendSkill = skills[1];
    final specialSkill = skills[2];
    final onAttackCooldown = widget.attackCooldown > 0;
    final onDefendCooldown = widget.defendCooldown > 0;
    final onSpecialCooldown = widget.specialCooldown > 0;
    final battleLocked = widget.isResolvingTurn || widget.isGameOver;
    final skillsDisabled = battleLocked || widget.isActiveCardDefeated;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ACTIVE CARD #${activeIndex + 1}: ${PhotalchemyCharacter.forType(activeCard.type).title.toUpperCase()}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: PhotalchemyPixelColors.goldBright,
                ),
              ),
              Text(
                'TEAM ${widget.teamCards.length}/4',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB5A9CC),
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _SkillCommandButton(
                key: const Key('battle_skill_attack'),
                skill: attackSkill,
                cooldownTurns: widget.attackCooldown,
                onTap: (skillsDisabled || onAttackCooldown)
                    ? null
                    : () => widget.onSkillSelected?.call(attackSkill),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _SkillCommandButton(
                key: const Key('battle_skill_defend'),
                skill: defendSkill,
                cooldownTurns: widget.defendCooldown,
                onTap: (skillsDisabled || onDefendCooldown)
                    ? null
                    : () => widget.onSkillSelected?.call(defendSkill),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _SkillCommandButton(
                key: const Key('battle_skill_special'),
                skill: specialSkill,
                cooldownTurns: widget.specialCooldown,
                onTap: (skillsDisabled || onSpecialCooldown)
                    ? null
                    : () => widget.onSkillSelected?.call(specialSkill),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _ChangeCardButton(
                key: const Key('battle_change_card_button'),
                onTap: battleLocked
                    ? null
                    : () => setState(() => _isSwitchingCard = true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardSwitcherPanel(int safeCardIndex) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: PhotalchemyPixelColors.bgPanel,
        border: Border.all(
          color: PhotalchemyPixelColors.goldBright,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SWITCH CARD (${widget.teamCards.length}/4)',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: PhotalchemyPixelColors.goldBright,
                ),
              ),
              TextButton(
                key: const Key('battle_cancel_switch_button'),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(() => _isSwitchingCard = false),
                child: const Text(
                  'CANCEL',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD9D0E8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 82,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.teamCards.length, (index) {
                final card = widget.teamCards[index];
                final isCurrent = index == safeCardIndex;
                final combatant = widget.teamCombatants[card.id];
                final isDefeated = combatant?.isDefeated ?? false;
                final character = PhotalchemyCharacter.forType(card.type);
                return Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 66),
                      child: PhotalchemyCardFrame(
                        key: Key('battle_switch_card_$index'),
                        type: card.type,
                        rarity: card.rarity,
                        isHighlighted: isCurrent,
                        onTap: isCurrent
                            ? () {
                                setState(() => _isSwitchingCard = false);
                              }
                            : (isDefeated ||
                                    widget.isResolvingTurn ||
                                    widget.isGameOver)
                                ? null
                                : () async {
                                    await widget.onSelectTeamCard?.call(index);
                                    if (mounted &&
                                        widget.activeCardIndex == index) {
                                      setState(
                                        () => _isSwitchingCard = false,
                                      );
                                    }
                                  },
                        bottomPlateChild: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  character.title.toUpperCase(),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: character.accentColor,
                                  ),
                                ),
                                Text(
                                  isDefeated
                                      ? 'DEFEATED'
                                      : 'HP ${combatant?.hp ?? 10}/${combatant?.maxHp ?? 10}',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: isCurrent
                                        ? PhotalchemyPixelColors.goldBright
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillCommandButton extends StatelessWidget {
  const _SkillCommandButton({
    super.key,
    required this.skill,
    this.cooldownTurns = 0,
    this.onTap,
  });

  final BattleCardSkill skill;
  final int cooldownTurns;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null;
    final subText =
        cooldownTurns > 0 ? 'RECHARGE (${cooldownTurns}T)' : skill.subtitle;

    return Material(
      color:
          isDisabled ? const Color(0xFF171224) : PhotalchemyPixelColors.bgPanel,
      shape: Border.all(
        color: isDisabled
            ? PhotalchemyPixelColors.bgFrameBorder
            : skill.accentColor,
        width: 1.5,
      ),
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: isDisabled ? 0.5 : 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                Image.asset(
                  skill.iconAsset,
                  width: 18,
                  height: 18,
                  filterQuality: FilterQuality.none,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          skill.name,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: skill.accentColor,
                          ),
                        ),
                      ),
                      Text(
                        subText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangeCardButton extends StatelessWidget {
  const _ChangeCardButton({
    super.key,
    this.onTap,
  });

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null;
    return Material(
      color: PhotalchemyPixelColors.actionPurple,
      shape: Border.all(
        color: PhotalchemyPixelColors.actionPurpleEdge,
        width: 1.5,
      ),
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: isDisabled ? 0.5 : 1.0,
          child: const Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                Icon(
                  Icons.swap_horiz,
                  size: 18,
                  color: PhotalchemyPixelColors.goldBright,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'CHANGE CARD',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        'COSTS 1 TURN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9,
                          color: Color(0xFFD9D0E8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CombatantStatusBar extends StatelessWidget {
  const _CombatantStatusBar({
    required this.iconAsset,
    required this.name,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.ratio,
    required this.barColor,
    required this.isStunned,
    this.trailingText,
  });

  final String iconAsset;
  final String name;
  final int hp;
  final int maxHp;
  final int shield;
  final double ratio;
  final Color barColor;
  final bool isStunned;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: PhotalchemyPixelColors.bgPanel,
        border: Border.all(
          color: PhotalchemyPixelColors.bgFrameBorder,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                iconAsset,
                width: 20,
                height: 20,
                filterQuality: FilterQuality.none,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
              ),
              if (isStunned) ...[
                const Chip(
                  label: Text('STUNNED'),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
              ],
              if (trailingText != null)
                Text(
                  trailingText!,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: PhotalchemyPixelColors.goldBright,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141020),
                    border: Border.all(
                      color: const Color(0xFF7B7094),
                      width: 1.5,
                    ),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    child: Container(color: barColor),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'HP: $hp / $maxHp  (Shield: $shield)',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: Color(0xFFD9D0E8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
