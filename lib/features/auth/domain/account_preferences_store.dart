import 'dart:convert';
import 'dart:io';

/// Local-only non-sensitive account & UI preferences (never stores passwords).
class AccountPreferences {
  const AccountPreferences({
    this.rememberMe = true,
    this.rememberedEmail,
    this.skipOpeningSequence = false,
  });

  factory AccountPreferences.fromJson(Map<String, dynamic> json) {
    final rememberMe = json['rememberMe'];
    final rememberedEmail = json['rememberedEmail'];
    final skipOpeningSequence = json['skipOpeningSequence'];
    return AccountPreferences(
      rememberMe: rememberMe is bool ? rememberMe : true,
      rememberedEmail: rememberedEmail is String && rememberedEmail.isNotEmpty
          ? rememberedEmail
          : null,
      skipOpeningSequence:
          skipOpeningSequence is bool ? skipOpeningSequence : false,
    );
  }

  final bool rememberMe;
  final String? rememberedEmail;
  final bool skipOpeningSequence;

  AccountPreferences copyWith({
    bool? rememberMe,
    String? rememberedEmail,
    bool clearRememberedEmail = false,
    bool? skipOpeningSequence,
  }) {
    return AccountPreferences(
      rememberMe: rememberMe ?? this.rememberMe,
      rememberedEmail: clearRememberedEmail
          ? null
          : (rememberedEmail ?? this.rememberedEmail),
      skipOpeningSequence: skipOpeningSequence ?? this.skipOpeningSequence,
    );
  }

  Map<String, dynamic> toJson() => {
        'rememberMe': rememberMe,
        if (rememberedEmail != null) 'rememberedEmail': rememberedEmail,
        'skipOpeningSequence': skipOpeningSequence,
      };
}

/// Abstract persistence interface for local account/settings preferences.
abstract class AccountPreferencesStore {
  Future<AccountPreferences> load();

  Future<void> save(AccountPreferences preferences);
}

/// Deterministic in-memory store used as the default in headless unit/widget tests.
class InMemoryAccountPreferencesStore implements AccountPreferencesStore {
  InMemoryAccountPreferencesStore({
    AccountPreferences initial = const AccountPreferences(),
  }) : _current = initial;

  AccountPreferences _current;

  @override
  Future<AccountPreferences> load() async => _current;

  @override
  Future<void> save(AccountPreferences preferences) async {
    _current = preferences;
  }
}

/// File-backed preferences store for device runs with safe I/O fallback.
class FileAccountPreferencesStore implements AccountPreferencesStore {
  FileAccountPreferencesStore({String? filePath})
      : _filePath = filePath ??
            '${Directory.systemTemp.path}${Platform.pathSeparator}photalchemy_prefs.json';

  final String _filePath;

  @override
  Future<AccountPreferences> load() async {
    try {
      final file = File(_filePath);
      if (!await file.exists()) {
        return const AccountPreferences();
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AccountPreferences.fromJson(decoded);
      }
    } catch (_) {
      // Safe fallback if local storage is unavailable or corrupted.
    }
    return const AccountPreferences();
  }

  @override
  Future<void> save(AccountPreferences preferences) async {
    try {
      final file = File(_filePath);
      await file.writeAsString(jsonEncode(preferences.toJson()));
    } catch (_) {
      // Non-fatal local persistence failure.
    }
  }
}
