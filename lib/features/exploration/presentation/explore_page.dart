import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/exploration/domain/location_service.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    this.hasPermission = true,
    this.onRequestPermission,
    this.onCapture,
    this.onPickGallery,
    this.locationPermission = LocationPermission.denied,
    this.currentCellName = 'Campus Plaza',
    this.currentCellKey,
    this.currentCellCaptures = 0,
    this.repeatDecayThreshold = 4,
    this.availableCells = const [],
    this.onSelectCell,
    this.onToggleLocationOptOut,
    this.lastRarityEvaluation,
    this.lastPhotoSource,
    this.lastMintedCard,
    this.brewSequenceId,
    this.isCapturingPhoto = false,
  });

  final bool hasPermission;
  final VoidCallback? onRequestPermission;
  final VoidCallback? onCapture;
  final VoidCallback? onPickGallery;
  final LocationPermission locationPermission;
  final String currentCellName;
  final String? currentCellKey;
  final int currentCellCaptures;
  final int repeatDecayThreshold;
  final List<ExplorationCellPreset> availableCells;
  final ValueChanged<ExplorationCellPreset>? onSelectCell;
  final ValueChanged<bool>? onToggleLocationOptOut;
  final RarityEvaluation? lastRarityEvaluation;
  final PhotoSourceType? lastPhotoSource;
  final GameCard? lastMintedCard;
  final int? brewSequenceId;
  final bool isCapturingPhoto;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _brewingAnimController;
  bool _isBrewAnimating = false;
  bool _isStandaloneAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _brewingAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _isBrewAnimating = false);
        }
      });
  }

  @override
  void didUpdateWidget(covariant ExplorePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.brewSequenceId != null &&
        oldWidget.brewSequenceId != null &&
        widget.brewSequenceId! > oldWidget.brewSequenceId!) {
      setState(() => _isBrewAnimating = true);
      _brewingAnimController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _brewingAnimController.dispose();
    super.dispose();
  }

  void _handleAction(VoidCallback? callback) {
    if (callback == null) return;
    if (widget.brewSequenceId != null) {
      // Wait for actual camera/gallery selection before playing brew reveal.
      callback.call();
      return;
    }
    setState(() => _isStandaloneAnalyzing = true);
    callback.call();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() => _isStandaloneAnalyzing = false);
      }
    });
  }

  String _dominantLabel(GameCard? card) {
    if (card == null) return 'READY';
    switch (card.type) {
      case CardType.attack:
        return 'CRIMSON';
      case CardType.defense:
        return 'COBALT';
      case CardType.stun:
        return 'AMBER';
      case CardType.reflect:
        return 'EMERALD';
    }
  }

  int _statFor(CardType type, GameCard? minted) {
    if (minted == null) {
      switch (type) {
        case CardType.attack:
          return 4;
        case CardType.defense:
          return 3;
        case CardType.stun:
          return 2;
        case CardType.reflect:
          return 3;
      }
    }
    final base = minted.stats.strength;
    return minted.type == type ? base * 2 + 10 : base + 6;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasPermission) {
      return Container(
        color: PhotalchemyPixelColors.bgDark,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: PhotalchemyPixelColors.bgPanel,
                border: Border.all(
                  color: PhotalchemyPixelColors.bgFrameBorder,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.no_photography_outlined,
                    size: 56,
                    color: PhotalchemyPixelColors.goldBright,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Camera Access Required',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: PhotalchemyPixelColors.goldBright,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Photalchemy needs camera access for live capture, or you can pick a photo from your gallery (EXIF stripped, zero location used).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFFD9D0E8),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: widget.onRequestPermission,
                    icon: const Icon(Icons.check),
                    label: const Text('Grant Camera Permission'),
                  ),
                  if (widget.onPickGallery != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('pick_gallery_button'),
                      onPressed: () => _handleAction(widget.onPickGallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Pick from Gallery'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final eval = widget.lastRarityEvaluation;
    final minted = widget.lastMintedCard;

    return Container(
      color: PhotalchemyPixelColors.bgDark,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scannerHeight =
              (constraints.maxHeight - 315).clamp(112.0, 210.0);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                const Center(
                  child: Text(
                    'PHOTO BREWING',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.8,
                      color: PhotalchemyPixelColors.goldBright,
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // KVKK Local-Only Location Banner
                _buildLocationBanner(context),
                const SizedBox(height: 8),

                // Blue-Bordered Pixel Scanner Box
                Center(
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxWidth: 276),
                    height: scannerHeight,
                    decoration: BoxDecoration(
                      color: const Color(0xFF263547),
                      border: Border.all(
                        color: PhotalchemyPixelColors.rightCardBorder,
                        width: 2,
                      ),
                    ),
                    child: _isStandaloneAnalyzing
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 10),
                                  Text(
                                    'Running on-device YOLO rarity & color transmutation...',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : (_isBrewAnimating || minted != null)
                            ? AnimatedBuilder(
                                animation: _brewingAnimController,
                                builder: (context, _) {
                                  final t = _isBrewAnimating
                                      ? _brewingAnimController.value
                                      : 1.0;
                                  final bgDarken = _isBrewAnimating
                                      ? (t < 0.14
                                          ? (t / 0.14)
                                          : t > 0.84
                                              ? (1.0 - (t - 0.84) / 0.16)
                                                  .clamp(0.0, 1.0)
                                              : 1.0)
                                      : 0.0;
                                  final cardOpacity = _isBrewAnimating
                                      ? ((t - 0.62) / 0.16).clamp(0.0, 1.0)
                                      : 1.0;
                                  final cardSlideT = _isBrewAnimating
                                      ? ((t - 0.62) / 0.24).clamp(0.0, 1.0)
                                      : 1.0;
                                  final cardOffsetY = (1.0 -
                                          Curves.easeOutCubic
                                              .transform(cardSlideT)) *
                                      10.0;

                                  return Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ColoredBox(
                                        color: Color.lerp(
                                          const Color(0xFF263547),
                                          const Color(0xFF141124),
                                          bgDarken,
                                        )!,
                                      ),
                                      if (minted != null && cardOpacity > 0.0)
                                        Center(
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Opacity(
                                              opacity: cardOpacity,
                                              child: Transform.translate(
                                                offset: Offset(0, cardOffsetY),
                                                child: PhotalchemyCardFrame(
                                                  type: minted.type,
                                                  rarity: minted.rarity,
                                                  isHighlighted: true,
                                                  bottomPlateChild: Center(
                                                    child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Text(
                                                        PhotalchemyCharacter
                                                                .forType(
                                                                    minted.type)
                                                            .title
                                                            .toUpperCase(),
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'monospace',
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (_isBrewAnimating)
                                        CustomPaint(
                                          painter: _PhotoBrewAnimationPainter(
                                            progress:
                                                _brewingAnimController.value,
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              )
                            : Stack(
                                alignment: Alignment.center,
                                children: [
                                  Image.asset(
                                    'assets/images/ui/viewfinder_brackets.png',
                                    width: scannerHeight * 0.68,
                                    height: scannerHeight * 0.68,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.none,
                                  ),
                                  const Positioned(
                                    bottom: 8,
                                    child: Text(
                                      'SCAN OBJECT',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.4,
                                        color:
                                            PhotalchemyPixelColors.cyanBracket,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),

                const SizedBox(height: 8),

                // Purple-Bordered Brewing Stats Panel
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PhotalchemyPixelColors.bgPanel,
                    border: Border.all(
                      color: PhotalchemyPixelColors.actionPurple,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DOMINANT: ${_dominantLabel(minted)}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: PhotalchemyPixelColors.greenPotion,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'RARITY: ${(eval?.rarity ?? minted?.rarity)?.name.toUpperCase() ?? 'UNSCANNED'}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: (eval?.rarity ?? minted?.rarity) != null
                              ? PhotalchemyRarityStyle.forRarity(
                                  (eval?.rarity ?? minted!.rarity),
                                ).accentColor
                              : PhotalchemyPixelColors.goldBright,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: _StatIconRow(
                              iconAsset: 'assets/icons/icon_attack.png',
                              label:
                                  'ATK: ${_statFor(CardType.attack, minted)}',
                            ),
                          ),
                          Expanded(
                            child: _StatIconRow(
                              iconAsset: 'assets/icons/icon_defense.png',
                              label:
                                  'DEF: ${_statFor(CardType.defense, minted)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: _StatIconRow(
                              iconAsset: 'assets/icons/icon_stun.png',
                              label: 'STUN: ${_statFor(CardType.stun, minted)}',
                            ),
                          ),
                          Expanded(
                            child: _StatIconRow(
                              iconAsset: 'assets/icons/icon_cauldron.png',
                              label:
                                  'REFL: ${_statFor(CardType.reflect, minted)}',
                            ),
                          ),
                        ],
                      ),
                      if (eval != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Last Score: YOLO ${eval.visualScore.toStringAsFixed(1)} '
                          '${eval.locationModifier >= 0 ? '+' : ''}${eval.locationModifier.toStringAsFixed(1)} loc '
                          '→ ${eval.finalScore.toStringAsFixed(1)} (${eval.rarity.name.toUpperCase()})',
                          key: const Key('explore_last_score_summary'),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: Color(0xFFB5A9CC),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Capture & Gallery Action Buttons
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      key: const Key('capture_camera_button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PhotalchemyPixelColors.playGold,
                        foregroundColor: const Color(0xFF281702),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.zero,
                        ),
                        side: const BorderSide(
                          color: PhotalchemyPixelColors.playGoldEdge,
                          width: 2,
                        ),
                      ),
                      onPressed: (widget.isCapturingPhoto ||
                              _isBrewAnimating ||
                              _isStandaloneAnalyzing)
                          ? null
                          : () => _handleAction(widget.onCapture),
                      icon: const Icon(Icons.camera),
                      label: const Text(
                        'Capture & Transmute',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (widget.onPickGallery != null)
                      OutlinedButton.icon(
                        key: const Key('pick_gallery_button'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: PhotalchemyPixelColors.actionPurple,
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                          side: const BorderSide(
                            color: PhotalchemyPixelColors.actionPurpleEdge,
                            width: 2,
                          ),
                        ),
                        onPressed: (widget.isCapturingPhoto ||
                                _isBrewAnimating ||
                                _isStandaloneAnalyzing)
                            ? null
                            : () => _handleAction(widget.onPickGallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text(
                          'Pick from Gallery',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLocationBanner(BuildContext context) {
    final isGranted = widget.locationPermission == LocationPermission.granted;
    final isDepleted =
        isGranted && widget.currentCellCaptures >= widget.repeatDecayThreshold;
    final cellLabel = isGranted && widget.currentCellKey != null
        ? '${widget.currentCellName} (${widget.currentCellKey})'
        : 'Privacy Fallback Mode (No GPS)';
    final statusLabel = !isGranted
        ? 'Local location off (KVKK opt-in) — pure YOLO mathematical rarity active'
        : isDepleted
            ? 'Cell depleted (${widget.currentCellCaptures}/${widget.repeatDecayThreshold}) — anti-farming decay active (Common cap)'
            : 'Local exploration bonus active (${widget.currentCellCaptures}/${widget.repeatDecayThreshold} captures in ~1.1km cell; zero cloud sync)';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: PhotalchemyPixelColors.bgPanel,
        border: Border.all(
          color:
              isDepleted ? Colors.orange : PhotalchemyPixelColors.bgFrameBorder,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                !isGranted
                    ? Icons.location_off_outlined
                    : isDepleted
                        ? Icons.warning_amber_rounded
                        : Icons.explore_outlined,
                size: 18,
                color: !isGranted
                    ? const Color(0xFFB5A9CC)
                    : isDepleted
                        ? Colors.orange
                        : PhotalchemyPixelColors.cyanBracket,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cellLabel,
                      key: const Key('explore_cell_label'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      statusLabel,
                      key: const Key('explore_rarity_status'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: Color(0xFFB5A9CC),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onToggleLocationOptOut != null)
                FilterChip(
                  key: const Key('location_opt_out_chip'),
                  label: Text(
                    isGranted ? 'Location On (Local)' : 'Opt-In Location',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                    ),
                  ),
                  selected: isGranted,
                  onSelected: (enabled) =>
                      widget.onToggleLocationOptOut!(!enabled),
                ),
            ],
          ),
          if (isGranted &&
              widget.availableCells.isNotEmpty &&
              widget.onSelectCell != null) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: widget.availableCells.map((preset) {
                  final selected = preset.cellKey == widget.currentCellKey;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: Key('cell_chip_${preset.cellKey}'),
                      label: Text(
                        preset.name,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) => widget.onSelectCell!(preset),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatIconRow extends StatelessWidget {
  const _StatIconRow({required this.iconAsset, required this.label});

  final String iconAsset;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          iconAsset,
          width: 20,
          height: 20,
          filterQuality: FilterQuality.none,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Continuous single-motion transmutation reveal animation played strictly after
/// a photo is taken or picked:
/// 1. `0.00..0.16`: Smooth white shutter flash easing out.
/// 2. `0.10..0.64`: 8 cyan & gold pixel sparks with 3-step fading trails spiral
///    inward into a brightening alchemy core.
/// 3. `0.56..0.84`: Radiant golden bloom expands and dissolves smoothly as the
///    brewed card emerges behind it.
/// 4. `0.78..1.00`: Subtle 4-corner golden `+` pixel sparkles twinkle around card.
class _PhotoBrewAnimationPainter extends CustomPainter {
  const _PhotoBrewAnimationPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final cx = size.width / 2;
    final cy = size.height / 2;
    final minDim = math.min(size.width, size.height);
    final paint = Paint()..isAntiAlias = false;

    // 1. Shutter flash (0.00..0.16)
    if (t < 0.16) {
      final flashT = t / 0.16;
      final alpha = flashT < 0.25
          ? (flashT / 0.25) * 0.85
          : (1.0 - Curves.easeOutQuad.transform((flashT - 0.25) / 0.75)) * 0.85;
      paint.color = Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawRect(Offset.zero & size, paint);
    }

    // 2. Converging spiral of 8 cyan & gold pixel sparks with fading trails (0.10..0.64)
    if (t >= 0.10 && t <= 0.64) {
      final ringT = ((t - 0.10) / 0.54).clamp(0.0, 1.0);
      final ease = Curves.easeInOutCubic.transform(ringT);
      final baseRadius = (1.0 - ease) * (minDim * 0.40);
      final baseAlpha = ringT < 0.15
          ? ringT / 0.15
          : ringT > 0.85
              ? (1.0 - ringT) / 0.15
              : 1.0;

      for (var i = 0; i < 8; i++) {
        final dotColor = i.isEven
            ? PhotalchemyPixelColors.cyanBracket
            : PhotalchemyPixelColors.goldBright;
        for (var trail = 0; trail < 3; trail++) {
          final trailT = (ringT - trail * 0.045).clamp(0.0, 1.0);
          final trailEase = Curves.easeInOutCubic.transform(trailT);
          final r = (1.0 - trailEase) * (minDim * 0.40);
          final angle = (i / 8.0) * math.pi * 2 + trailEase * 3.4;
          final x = cx + math.cos(angle) * r;
          final y = cy + math.sin(angle) * r;
          final trailAlpha = baseAlpha * (1.0 - trail * 0.34);
          final blockSize = 6.0 - trail * 1.2;
          paint.color = dotColor.withValues(alpha: trailAlpha.clamp(0.0, 1.0));
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x, y),
              width: blockSize,
              height: blockSize,
            ),
            paint,
          );
        }
      }

      // Brightening core pixel cross as sparks converge
      if (ringT > 0.45) {
        final coreAlpha = ((ringT - 0.45) / 0.55).clamp(0.0, 1.0);
        final coreSize = 8.0 + coreAlpha * 10.0;
        paint.color = const Color(0xFFFFF59D).withValues(alpha: coreAlpha);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: coreSize,
            height: coreSize,
          ),
          paint,
        );
      }
      // Keep baseRadius referenced cleanly
      if (baseRadius < 0) return;
    }

    // 3. Golden transmutation bloom expanding & dissolving smoothly (0.56..0.84)
    if (t >= 0.56 && t <= 0.84) {
      final bloomT = ((t - 0.56) / 0.28).clamp(0.0, 1.0);
      final expandT = (bloomT / 0.42).clamp(0.0, 1.0);
      final fadeT = ((bloomT - 0.42) / 0.58).clamp(0.0, 1.0);
      final alpha = bloomT < 0.42
          ? Curves.easeOut.transform(expandT) * 0.88
          : (1.0 - Curves.easeOutCubic.transform(fadeT)) * 0.88;
      final radius = Curves.easeOutCubic.transform(expandT) * (minDim * 0.55);

      paint.color = PhotalchemyPixelColors.goldBright.withValues(alpha: alpha);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: radius * 2.2,
          height: radius * 2.2,
        ),
        paint,
      );
      if (alpha > 0.2) {
        paint.color = const Color(0xFFFFF59D)
            .withValues(alpha: (alpha * 0.75).clamp(0.0, 1.0));
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: radius * 1.1,
            height: radius * 1.1,
          ),
          paint,
        );
      }
    }

    // 4. Four corner golden `+` sparkles twinkling around the revealed card (0.78..1.00)
    if (t >= 0.78) {
      final sparkT = ((t - 0.78) / 0.22).clamp(0.0, 1.0);
      final offsets = [
        Offset(cx - minDim * 0.36, cy - minDim * 0.34),
        Offset(cx + minDim * 0.36, cy - minDim * 0.32),
        Offset(cx - minDim * 0.35, cy + minDim * 0.34),
        Offset(cx + minDim * 0.35, cy + minDim * 0.32),
      ];
      for (var i = 0; i < offsets.length; i++) {
        final local = ((sparkT * 1.25 - i * 0.08).clamp(0.0, 1.0));
        if (local <= 0.0) continue;
        final alpha = math.sin(local * math.pi);
        final pos = offsets[i];
        paint.color = const Color(0xFFFFF59D).withValues(alpha: alpha);
        canvas.drawRect(
            Rect.fromCenter(center: pos, width: 4, height: 4), paint);
        paint.color =
            PhotalchemyPixelColors.goldBright.withValues(alpha: alpha * 0.9);
        canvas.drawRect(
          Rect.fromCenter(center: pos.translate(-4, 0), width: 3, height: 3),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: pos.translate(4, 0), width: 3, height: 3),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: pos.translate(0, -4), width: 3, height: 3),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: pos.translate(0, 4), width: 3, height: 3),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PhotoBrewAnimationPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
