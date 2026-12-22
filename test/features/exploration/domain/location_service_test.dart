import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/features/exploration/domain/location_service.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';
import 'package:photalchemy/features/exploration/presentation/explore_page.dart';

void main() {
  group('SimulatedLocationService KVKK opt-in defaults', () {
    test(
        'starts with LocationPermission.denied by default (strict KVKK opt-in)',
        () async {
      final service = SimulatedLocationService();
      expect(service.permission, LocationPermission.denied);
      expect(service.currentLocation, isNull);

      final snapshot = await service.getCurrentSnapshot();
      expect(snapshot.isLocationActive, isFalse);
      expect(snapshot.location, isNull);
    });

    test('supports explicit opt-in, multi-cell travel, and opt-out', () async {
      final service = SimulatedLocationService();
      await service.setOptOut(false);

      expect(service.permission, LocationPermission.granted);
      expect(service.currentCellName, 'Campus Plaza');
      expect(service.currentLocation?.cellKey, '38.72:35.48');

      service.selectCell(service.availableCells[1]);
      final snapshot = await service.getCurrentSnapshot();
      expect(snapshot.isLocationActive, isTrue);
      expect(snapshot.cellName, 'Citadel Ruins');
      expect(snapshot.location?.cellKey, '38.75:35.51');

      await service.setOptOut(true);
      expect(service.permission, LocationPermission.optedOut);
      expect(service.currentLocation, isNull);
    });
  });

  group('AppController local-only location & gallery isolation', () {
    test(
        'tracks cell captures strictly in local memory after opt-in and resets in new cell',
        () async {
      final locationService = SimulatedLocationService();
      final controller = AppController(locationService: locationService);
      addTearDown(controller.dispose);

      // Default is KVKK Opt-In OFF -> capture does not touch cell counters
      expect(controller.locationPermission, LocationPermission.denied);
      await controller.captureAndTransmute();
      expect(controller.currentCellCaptures, 0);

      // Opt in explicitly
      await controller.toggleLocationOptOut(false);
      expect(controller.locationPermission, LocationPermission.granted);

      for (var i = 0; i < controller.repeatDecayThreshold; i++) {
        await controller.captureAndTransmute();
      }
      expect(controller.currentCellCaptures, controller.repeatDecayThreshold);
      expect(controller.isCurrentCellDepleted, isTrue);

      // Travel to Citadel Ruins -> fresh local counter
      controller.selectExplorationCell(controller.availableCells[1]);
      expect(controller.currentCellName, 'Citadel Ruins');
      expect(controller.currentCellCaptures, 0);
      expect(controller.isCurrentCellDepleted, isFalse);
    });

    test('gallery selection never queries location or increments cell captures',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await controller.toggleLocationOptOut(false);
      expect(controller.locationPermission, LocationPermission.granted);
      expect(controller.currentCellCaptures, 0);

      await controller.pickFromGalleryAndTransmute();
      expect(controller.currentCellCaptures, 0);
      expect(controller.lastRarityEvaluation?.locationModifier, 0.0);
    });
  });

  group('ExplorePage location banner and gallery controls', () {
    testWidgets('renders opt-in chip, cell chips, and gallery picker action',
        (tester) async {
      var optedOutToggled = false;
      var galleryTapped = false;
      ExplorationCellPreset? selectedPreset;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExplorePage(
              locationPermission: LocationPermission.granted,
              currentCellName: 'Campus Plaza',
              currentCellKey: '38.72:35.48',
              currentCellCaptures: 4,
              repeatDecayThreshold: 4,
              availableCells: SimulatedLocationService.defaultCells,
              onSelectCell: (preset) => selectedPreset = preset,
              onToggleLocationOptOut: (optOut) => optedOutToggled = optOut,
              onPickGallery: () => galleryTapped = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('explore_cell_label')), findsOneWidget);
      expect(find.textContaining('Campus Plaza (38.72:35.48)'), findsOneWidget);
      expect(find.textContaining('Cell depleted (4/4)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cell_chip_38.75:35.51')));
      expect(selectedPreset?.name, 'Citadel Ruins');

      await tester.tap(find.byKey(const Key('location_opt_out_chip')));
      expect(optedOutToggled, isTrue);

      await tester.tap(find.byKey(const Key('pick_gallery_button')));
      await tester.pump(const Duration(milliseconds: 700));
      expect(galleryTapped, isTrue);
    });
  });
}
