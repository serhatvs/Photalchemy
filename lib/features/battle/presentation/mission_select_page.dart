import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

/// Retro pixel-art Dungeon Mission Select screen placed between Main Menu
/// (`PLAY BATTLE`) and the Battle Arena.
class MissionSelectPage extends StatelessWidget {
  const MissionSelectPage({
    super.key,
    this.missions = DungeonMission.all,
    this.clearedMissionIds = const {},
    required this.onSelectMission,
    this.onBack,
    this.embedded = false,
  });

  final List<DungeonMission> missions;
  final Set<String> clearedMissionIds;
  final ValueChanged<DungeonMission> onSelectMission;
  final VoidCallback? onBack;
  final bool embedded;

  Color _difficultyColor(String difficulty) {
    switch (difficulty) {
      case 'EASY':
        return PhotalchemyPixelColors.greenPotion;
      case 'NORMAL':
        return PhotalchemyPixelColors.bluePotion;
      case 'HARD':
        return PhotalchemyPixelColors.goldBright;
      case 'BOSS':
        return PhotalchemyPixelColors.quitRed;
      default:
        return PhotalchemyPixelColors.cyanBracket;
    }
  }

  @override
  Widget build(BuildContext context) {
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
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const Center(
              child: PixelBitmapText(
                'MISSIONS',
                color: PhotalchemyPixelColors.goldBright,
                pixelSize: 2.6,
                letterSpacingPixels: 1,
                outlineColor: PhotalchemyPixelColors.goldDark,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'STEP 1/2 · SELECT ENEMY',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB5A9CC),
                  ),
                ),
                Text(
                  '${clearedMissionIds.length}/${missions.length} CLEARED',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: PhotalchemyPixelColors.greenPotion,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 1.5,
              color: PhotalchemyPixelColors.bgFrameBorder,
            ),
            const SizedBox(height: 10),

            // Scrollable Dungeon Stage Cards
            Expanded(
              child: ListView.separated(
                itemCount: missions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final mission = missions[index];
                  final isCleared = clearedMissionIds.contains(mission.id);
                  final diffColor = _difficultyColor(mission.difficulty);

                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: PhotalchemyPixelColors.bgPanel,
                      border: Border.all(
                        color: isCleared
                            ? PhotalchemyPixelColors.greenPotion
                            : PhotalchemyPixelColors.bgFrameBorder,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 58,
                          child: PhotalchemyCardFrame(
                            type: mission.enemySignatureType,
                            rarity: mission.enemyRarity,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'STAGE ${mission.stageNumber}',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFB5A9CC),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: diffColor.withAlpha(40),
                                      border: Border.all(
                                        color: diffColor,
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      mission.difficulty,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: diffColor,
                                      ),
                                    ),
                                  ),
                                  if (isCleared)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: PhotalchemyPixelColors
                                            .greenPotion
                                            .withAlpha(40),
                                        border: Border.all(
                                          color: PhotalchemyPixelColors
                                              .greenPotion,
                                          width: 1,
                                        ),
                                      ),
                                      child: const Text(
                                        'CLEARED',
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: PhotalchemyPixelColors
                                              .greenPotion,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                mission.enemyName,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                mission.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                  color: Color(0xFFB5A9CC),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'HP: ${mission.enemyMaxHp}',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFD83A3A),
                                    ),
                                  ),
                                  PixelBevelButton(
                                    key: Key('mission_start_${mission.id}'),
                                    label: 'SELECT',
                                    fillColor: PhotalchemyPixelColors.playGold,
                                    edgeColor:
                                        PhotalchemyPixelColors.playGoldEdge,
                                    width: 96,
                                    height: 30,
                                    pixelSize: 1.5,
                                    onPressed: () => onSelectMission(mission),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            if (onBack != null) ...[
              const SizedBox(height: 10),
              Center(
                child: PixelBevelButton(
                  key: const Key('mission_select_back_button'),
                  label: 'BACK',
                  fillColor: PhotalchemyPixelColors.gearBg,
                  edgeColor: PhotalchemyPixelColors.gearShadow,
                  width: 150,
                  height: 34,
                  pixelSize: 1.8,
                  onPressed: onBack!,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (embedded) return content;

    return Scaffold(
      backgroundColor: PhotalchemyPixelColors.bgDark,
      body: SafeArea(child: content),
    );
  }
}
