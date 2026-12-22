import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

void main() {
  group('PhotalchemyRarityStyle & PhotalchemyCharacter mapping', () {
    test(
        'resolves unique (frameAsset, characterAsset) pairs across all 4x4 combinations',
        () {
      final seenPairs = <(String, String)>{};
      for (final rarity in CardRarity.values) {
        final style = PhotalchemyRarityStyle.forRarity(rarity);
        expect(
            style.frameAsset, 'assets/images/cards/frame_${rarity.name}.png');
        for (final type in CardType.values) {
          final character = PhotalchemyCharacter.forType(type);
          expect(
            character.characterAsset,
            'assets/images/cards/char_${type.name}.png',
          );
          seenPairs.add((style.frameAsset, character.characterAsset));
        }
      }
      expect(seenPairs, hasLength(16));
    });
  });

  group('PhotalchemyCardFrame 2-layer composition', () {
    testWidgets('Epic Attack renders Gold frame_epic beneath char_attack',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: PhotalchemyCardFrame(
                type: CardType.attack,
                rarity: CardRarity.epic,
                width: 128,
              ),
            ),
          ),
        ),
      );

      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));

      expect(images[0].filterQuality, FilterQuality.none);
      expect(images[1].filterQuality, FilterQuality.none);
      expect(
        (images[0].image as AssetImage).assetName,
        'assets/images/cards/frame_epic.png',
      );
      expect(
        (images[1].image as AssetImage).assetName,
        'assets/images/cards/char_attack.png',
      );
    });

    testWidgets('Common Stun renders Silver frame_common beneath char_stun',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: PhotalchemyCardFrame(
                type: CardType.stun,
                rarity: CardRarity.common,
                width: 128,
              ),
            ),
          ),
        ),
      );

      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));

      expect(
        (images[0].image as AssetImage).assetName,
        'assets/images/cards/frame_common.png',
      );
      expect(
        (images[1].image as AssetImage).assetName,
        'assets/images/cards/char_stun.png',
      );
    });

    testWidgets(
        'bottomPlateChild insets stay strictly inside the safe lower purple plate',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: PhotalchemyCardFrame(
                type: CardType.attack,
                rarity: CardRarity.common,
                width: 128,
                bottomPlateChild: Text('SAFE'),
              ),
            ),
          ),
        ),
      );

      final cardSize = tester.getSize(find.byType(Stack).last);
      final positioned = tester.widget<Positioned>(find.byType(Positioned));
      expect(positioned.left!, greaterThanOrEqualTo(cardSize.width * 0.20));
      expect(positioned.right!, greaterThanOrEqualTo(cardSize.width * 0.20));
      expect(positioned.top!, greaterThanOrEqualTo(cardSize.height * 0.66));
      expect(positioned.bottom!, greaterThanOrEqualTo(cardSize.height * 0.13));
    });
  });
}
