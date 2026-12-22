import 'package:flutter/material.dart';
import 'package:photalchemy/features/intro/presentation/main_menu_view.dart';
import 'package:photalchemy/features/intro/presentation/opening_flask_painter.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

/// Plays the animated 7-frame pixel-art potion transmutation opening sequence
/// and transitions smoothly into the Frame 8 Main Menu.
class OpeningSequencePage extends StatefulWidget {
  const OpeningSequencePage({
    super.key,
    this.skipIntro = false,
    this.introDuration = const Duration(milliseconds: 4200),
    this.isAuthenticated = false,
    this.displayName,
    this.onIntroFinished,
    required this.onPlayBattle,
    required this.onBrewCard,
    required this.onMyDeck,
    required this.onOpenSettings,
    required this.onQuit,
  });

  final bool skipIntro;
  final Duration introDuration;
  final bool isAuthenticated;
  final String? displayName;
  final VoidCallback? onIntroFinished;
  final VoidCallback onPlayBattle;
  final VoidCallback onBrewCard;
  final VoidCallback onMyDeck;
  final VoidCallback onOpenSettings;
  final VoidCallback onQuit;

  @override
  State<OpeningSequencePage> createState() => _OpeningSequencePageState();
}

class _OpeningSequencePageState extends State<OpeningSequencePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late bool _showMenu;

  @override
  void initState() {
    super.initState();
    _showMenu = widget.skipIntro;
    _controller = AnimationController(
      vsync: this,
      duration: widget.introDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && !_showMenu) {
          if (widget.onIntroFinished != null) {
            widget.onIntroFinished!();
          } else {
            setState(() => _showMenu = true);
          }
        }
      });

    if (!_showMenu) {
      _controller.forward();
    }
  }

  void _skipToMenu() {
    if (_showMenu) return;
    _controller.stop();
    if (widget.onIntroFinished != null) {
      widget.onIntroFinished!();
    } else {
      setState(() => _showMenu = true);
    }
  }

  void _replayIntro() {
    setState(() => _showMenu = false);
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const openingBg = Color(0xFF1A1724);
    const openingBorder = Color(0xFF4A355B);

    return Scaffold(
      backgroundColor: _showMenu ? PhotalchemyPixelColors.bgDark : openingBg,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          child: _showMenu
              ? MainMenuView(
                  key: const ValueKey('main_menu_view'),
                  isAuthenticated: widget.isAuthenticated,
                  displayName: widget.displayName,
                  onPlayBattle: widget.onPlayBattle,
                  onBrewCard: widget.onBrewCard,
                  onMyDeck: widget.onMyDeck,
                  onOpenSettings: widget.onOpenSettings,
                  onQuit: widget.onQuit,
                  onReplayIntro: _replayIntro,
                )
              : GestureDetector(
                  key: const Key('opening_sequence_canvas'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _skipToMenu,
                  child: Container(
                    color: openingBg,
                    padding: const EdgeInsets.all(6),
                    child: Container(
                      width: double.infinity,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: openingBg,
                        border: Border.all(
                          color: openingBorder,
                          width: 1.5,
                        ),
                      ),
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          return CustomPaint(
                            painter: OpeningFlaskPainter(
                              progress: _controller.value,
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
