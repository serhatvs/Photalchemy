import 'package:photalchemy/features/cards/domain/game_card.dart';

/// Represents a selectable dungeon encounter stage in Photalchemy.
class DungeonMission {
  const DungeonMission({
    required this.id,
    required this.stageNumber,
    required this.title,
    required this.enemyName,
    required this.difficulty,
    required this.enemyMaxHp,
    required this.enemySignatureType,
    required this.enemyRarity,
    required this.description,
  });

  final String id;
  final int stageNumber;
  final String title;
  final String enemyName;
  final String difficulty;
  final int enemyMaxHp;
  final CardType enemySignatureType;
  final CardRarity enemyRarity;
  final String description;

  static const List<DungeonMission> all = [
    DungeonMission(
      id: 'mission-1',
      stageNumber: 1,
      title: 'Outskirts Gate',
      enemyName: 'Cavern Apprentice',
      difficulty: 'EASY',
      enemyMaxHp: 10,
      enemySignatureType: CardType.defense,
      enemyRarity: CardRarity.common,
      description: 'A cautious rookie alchemist guarding the outer dungeon.',
    ),
    DungeonMission(
      id: 'mission-2',
      stageNumber: 2,
      title: 'Iron Foundry',
      enemyName: 'Iron Gatekeeper',
      difficulty: 'NORMAL',
      enemyMaxHp: 12,
      enemySignatureType: CardType.attack,
      enemyRarity: CardRarity.uncommon,
      description: 'Relentless striker forging heavy blows each turn.',
    ),
    DungeonMission(
      id: 'mission-3',
      stageNumber: 3,
      title: 'Spark Spire',
      enemyName: 'Storm Conjurer',
      difficulty: 'HARD',
      enemyMaxHp: 15,
      enemySignatureType: CardType.stun,
      enemyRarity: CardRarity.rare,
      description: 'Disrupts opponents with volatile golden stun flares.',
    ),
    DungeonMission(
      id: 'mission-4',
      stageNumber: 4,
      title: 'Rift Sanctum',
      enemyName: 'Grand Alchemist',
      difficulty: 'BOSS',
      enemyMaxHp: 18,
      enemySignatureType: CardType.reflect,
      enemyRarity: CardRarity.epic,
      description: 'Master of arcane reflection guarding the exit portal.',
    ),
  ];
}
