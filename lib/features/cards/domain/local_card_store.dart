import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

/// Resolves Android's permanent app `filesDir` via `photalchemy/storage` so
/// saved characters and preferences survive OS cache clears and app restarts.
Future<String?> resolveAppFilesDir({
  MethodChannel channel = const MethodChannel('photalchemy/storage'),
}) async {
  try {
    final path = await channel.invokeMethod<String>('getAppFilesDir');
    if (path == null || path.trim().isEmpty) return null;
    return path;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// Persistence contract for locally minted guest characters prior to account
/// sign-in.
abstract class LocalCardStore {
  Future<List<GameCard>> loadCards();

  Future<void> saveCards(List<GameCard> cards);

  Future<void> clear();
}

/// Deterministic in-memory local card store for unit and widget tests.
class InMemoryLocalCardStore implements LocalCardStore {
  InMemoryLocalCardStore([List<GameCard>? initial])
      : _cards = List<GameCard>.from(initial ?? const []);

  List<GameCard> _cards;

  @override
  Future<List<GameCard>> loadCards() async => List<GameCard>.from(_cards);

  @override
  Future<void> saveCards(List<GameCard> cards) async {
    _cards = List<GameCard>.from(cards);
  }

  @override
  Future<void> clear() async {
    _cards = [];
  }
}

/// File-backed JSON store for locally brewed characters.
class FileLocalCardStore implements LocalCardStore {
  FileLocalCardStore({String? filePath})
      : _filePath = filePath ??
            '${Directory.systemTemp.path}${Platform.pathSeparator}photalchemy_guest_cards.json';

  final String _filePath;

  @override
  Future<List<GameCard>> loadCards() async {
    try {
      final file = File(_filePath);
      if (!await file.exists()) {
        return const [];
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => GameCard.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveCards(List<GameCard> cards) async {
    try {
      final file = File(_filePath);
      await file.parent.create(recursive: true);
      final encoded = jsonEncode(cards.map((c) => c.toJson()).toList());
      await file.writeAsString(encoded);
    } catch (_) {
      // Non-fatal local persistence failure.
    }
  }

  @override
  Future<void> clear() async {
    try {
      final file = File(_filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
