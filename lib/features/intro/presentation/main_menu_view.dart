import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

/// Frame 8 Main Menu matching the Photalchemy retro pixel-art storyboard.
class MainMenuView extends StatelessWidget {
  const MainMenuView({
    super.key,
    required this.onPlayBattle,
    required this.onBrewCard,
    required this.onMyDeck,
    required this.onOpenSettings,
    required this.onQuit,
    this.onReplayIntro,
    this.isAuthenticated = false,
    this.displayName,
  });

  final VoidCallback onPlayBattle;
  final VoidCallback onBrewCard;
  final VoidCallback onMyDeck;
  final VoidCallback onOpenSettings;
  final VoidCallback onQuit;
  final VoidCallback? onReplayIntro;
  final bool isAuthenticated;
  final String? displayName;

  @override
  Widget build(BuildContext context) {
    return Container(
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 32).clamp(0, 2000),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top Account Status Badge + Settings Gear
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: InkWell(
                            key: const Key('menu_account_banner'),
                            onTap: onOpenSettings,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: PhotalchemyPixelColors.bgPanel,
                                border: Border.all(
                                  color: isAuthenticated
                                      ? PhotalchemyPixelColors.greenPotion
                                      : PhotalchemyPixelColors.goldBright,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAuthenticated
                                        ? Icons.verified_user_outlined
                                        : Icons.person_outline,
                                    size: 16,
                                    color: isAuthenticated
                                        ? PhotalchemyPixelColors.greenPotion
                                        : PhotalchemyPixelColors.goldBright,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      isAuthenticated
                                          ? (displayName ?? 'ALCHEMIST')
                                              .toUpperCase()
                                          : 'GUEST · SIGN IN',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isAuthenticated
                                            ? PhotalchemyPixelColors.greenPotion
                                            : PhotalchemyPixelColors.goldBright,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _PixelGearButton(
                          key: const Key('menu_settings_button'),
                          onPressed: onOpenSettings,
                        ),
                      ],
                    ),

                    const SizedBox(height: 60),

                    // Title Banner ("PHOTALCHEMY")
                    _PixelTitleBanner(
                      key: const Key('menu_title_banner'),
                      onTap: onReplayIntro,
                    ),

                    const SizedBox(height: 16),

                    // 3 Alchemy Sub-icons + thin purple divider
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Image.asset(
                            'assets/icons/icon_potion_red.png',
                            width: 26,
                            height: 26,
                            filterQuality: FilterQuality.none,
                          ),
                          Image.asset(
                            'assets/icons/icon_cauldron.png',
                            width: 26,
                            height: 26,
                            filterQuality: FilterQuality.none,
                          ),
                          Image.asset(
                            'assets/icons/icon_stun.png',
                            width: 26,
                            height: 26,
                            filterQuality: FilterQuality.none,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 1.5,
                      color: PhotalchemyPixelColors.bgFrameBorder,
                    ),

                    const SizedBox(height: 22),

                    // 3-Card Hero Showcase Row
                    Transform.translate(
                      offset: const Offset(0, -48),
                      child: const _HeroCardsShowcase(),
                    ),

                    const SizedBox(height: 28),

                    // Sleek Pixel Action Buttons Stack
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PixelBevelButton(
                          key: const Key('menu_play_battle_button'),
                          label: 'PLAY BATTLE',
                          fillColor: PhotalchemyPixelColors.playGold,
                          edgeColor: PhotalchemyPixelColors.playGoldEdge,
                          width: 204,
                          height: 38,
                          pixelSize: 2.0,
                          onPressed: onPlayBattle,
                        ),
                        const SizedBox(height: 12),
                        PixelBevelButton(
                          key: const Key('menu_brew_card_button'),
                          label: 'BREW CARD',
                          fillColor: PhotalchemyPixelColors.actionPurple,
                          edgeColor: PhotalchemyPixelColors.actionPurpleEdge,
                          width: 204,
                          height: 36,
                          pixelSize: 2.0,
                          onPressed: onBrewCard,
                        ),
                        const SizedBox(height: 12),
                        PixelBevelButton(
                          key: const Key('menu_my_deck_button'),
                          label: 'MY DECK',
                          fillColor: PhotalchemyPixelColors.actionPurple,
                          edgeColor: PhotalchemyPixelColors.actionPurpleEdge,
                          width: 204,
                          height: 36,
                          pixelSize: 2.0,
                          onPressed: onMyDeck,
                        ),
                        const SizedBox(height: 16),
                        PixelBevelButton(
                          key: const Key('menu_quit_button'),
                          label: 'QUIT',
                          fillColor: PhotalchemyPixelColors.quitRed,
                          edgeColor: PhotalchemyPixelColors.quitRedEdge,
                          width: 140,
                          height: 34,
                          pixelSize: 1.8,
                          onPressed: onQuit,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PixelGearButton extends StatelessWidget {
  const _PixelGearButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Settings',
      child: InkWell(
        onTap: onPressed,
        child: Container(
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: PhotalchemyPixelColors.gearBg,
            border: Border(
              top: BorderSide(
                color: PhotalchemyPixelColors.gearHighlight,
                width: 1.5,
              ),
              left: BorderSide(
                color: PhotalchemyPixelColors.gearHighlight,
                width: 1.5,
              ),
              right: BorderSide(
                color: PhotalchemyPixelColors.gearShadow,
                width: 1.5,
              ),
              bottom: BorderSide(
                color: PhotalchemyPixelColors.gearShadow,
                width: 2.5,
              ),
            ),
          ),
          child: const PixelArtSprite(
            grid: PhotalchemyPixelSprites.gearGrid,
            palette: PhotalchemyPixelSprites.gearPalette,
            width: 22,
            height: 22,
          ),
        ),
      ),
    );
  }
}

class _PixelTitleBanner extends StatelessWidget {
  const _PixelTitleBanner({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: onTap != null ? 'Tap to replay opening sequence' : '',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: PhotalchemyPixelColors.bgPanel,
            border: Border.all(
              color: PhotalchemyPixelColors.goldBright,
              width: 2.0,
            ),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: PixelBitmapText(
              'PHOTALCHEMY',
              color: PhotalchemyPixelColors.goldBright,
              pixelSize: 3.0,
              letterSpacingPixels: 1,
              outlineColor: PhotalchemyPixelColors.goldDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCardsShowcase extends StatelessWidget {
  const _HeroCardsShowcase();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(
          width: 78,
          child: PhotalchemyCardFrame(
            type: CardType.defense,
            rarity: CardRarity.uncommon,
          ),
        ),
        const SizedBox(width: 8),
        Transform.translate(
          offset: const Offset(0, -6),
          child: const SizedBox(
            width: 96,
            child: PhotalchemyCardFrame(
              type: CardType.stun,
              rarity: CardRarity.epic,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const SizedBox(
          width: 78,
          child: PhotalchemyCardFrame(
            type: CardType.reflect,
            rarity: CardRarity.rare,
          ),
        ),
      ],
    );
  }
}
