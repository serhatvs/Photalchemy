import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/core/storage/firestore_gateway.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';

void main() {
  group('UserProfile serialization and KVKK data minimization', () {
    test('round-trips JSON with zero location or cell fields', () {
      final profile = UserProfile(
        id: 'user_123',
        email: 'alchemist@photalchemy.io',
        displayName: 'Alchemist',
        isAnonymous: false,
        notificationsEnabled: true,
      );

      final json = profile.toJson();
      expect(json.containsKey('cellCaptureCounts'), isFalse);
      expect(json.containsKey('location'), isFalse);

      final decoded = UserProfile.fromJson(json);
      expect(decoded.id, 'user_123');
      expect(decoded.email, 'alchemist@photalchemy.io');
      expect(decoded.displayName, 'Alchemist');
      expect(decoded.notificationsEnabled, isTrue);
    });

    test('rejects unexpected profile fields when decoding stored JSON', () {
      expect(
        () => UserProfile.fromJson({
          'id': 'user_123',
          'isAnonymous': false,
          'notificationsEnabled': false,
          'locationCell': '38.72:35.48',
        }),
        throwsFormatException,
      );
    });

    test('rejects empty id', () {
      expect(
        () => UserProfile(id: '  ', isAnonymous: false),
        throwsArgumentError,
      );
    });
  });

  group('FirestoreProfileRepository and KVKK Security Rules', () {
    late RuleEnforcingInMemoryFirestoreGateway gateway;
    String? currentUid;
    late FirestoreProfileRepository repository;

    setUp(() {
      gateway = RuleEnforcingInMemoryFirestoreGateway();
      currentUid = 'user_alice';
      repository = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => currentUid,
      );
    });

    test('authenticated owner can create, read, update consent, and delete',
        () async {
      final profile = UserProfile(
        id: 'user_alice',
        email: 'alice@photalchemy.io',
        isAnonymous: false,
      );

      await repository.saveProfile(userId: 'user_alice', profile: profile);
      final loaded = await repository.getProfile(userId: 'user_alice');
      expect(loaded?.email, 'alice@photalchemy.io');
      expect(loaded?.notificationsEnabled, isFalse);

      await repository.saveProfile(
        userId: 'user_alice',
        profile: profile.copyWith(notificationsEnabled: true),
      );
      final updated = await repository.getProfile(userId: 'user_alice');
      expect(updated?.notificationsEnabled, isTrue);

      await repository.deleteProfile(userId: 'user_alice');
      expect(await repository.getProfile(userId: 'user_alice'), isNull);
    });

    test('firestore.rules rejects all profile fields outside the allowlist',
        () async {
      const locationAliases = [
        'location',
        'cellCaptureCounts',
        'locationCell',
        'location_cell',
        'latitude',
        'longitude',
        'coordinates',
        'geohash',
      ];

      for (final field in locationAliases) {
        expect(
          () => gateway.setDocument(
            path: 'users/user_alice',
            data: {
              'id': 'user_alice',
              'isAnonymous': false,
              'notificationsEnabled': false,
              field: '38.72:35.48',
            },
            authenticatedUid: 'user_alice',
          ),
          throwsA(isA<FirestoreSecurityException>()),
          reason: '$field must not be persisted in a profile',
        );
      }
    });

    test('rejects incorrectly typed optional profile fields', () async {
      expect(
        () => gateway.setDocument(
          path: 'users/user_alice',
          data: {
            'id': 'user_alice',
            'email': {'value': 'alice@photalchemy.io'},
            'isAnonymous': false,
            'notificationsEnabled': false,
          },
          authenticatedUid: 'user_alice',
        ),
        throwsA(isA<FirestoreSecurityException>()),
      );
    });

    test('rejects unauthenticated profile reads and writes', () async {
      currentUid = null;
      expect(
        () => repository.getProfile(userId: 'user_alice'),
        throwsA(isA<ProfileRepositoryException>()),
      );
      expect(
        () => repository.saveProfile(
          userId: 'user_alice',
          profile: UserProfile(id: 'user_alice', isAnonymous: false),
        ),
        throwsA(isA<ProfileRepositoryException>()),
      );
    });

    test('rejects cross-user profile reads, writes, and deletes', () async {
      await repository.saveProfile(
        userId: 'user_alice',
        profile: UserProfile(id: 'user_alice', isAnonymous: false),
      );

      currentUid = 'user_bob';
      expect(
        () => repository.getProfile(userId: 'user_alice'),
        throwsA(isA<ProfileRepositoryException>()),
      );
      expect(
        () => repository.saveProfile(
          userId: 'user_alice',
          profile: UserProfile(id: 'user_alice', isAnonymous: false),
        ),
        throwsA(isA<ProfileRepositoryException>()),
      );
      expect(
        () => repository.deleteProfile(userId: 'user_alice'),
        throwsA(isA<ProfileRepositoryException>()),
      );
    });

    test('default-deny rule blocks arbitrary root collections', () async {
      expect(
        () => gateway.getDocument(
          path: 'admin_secrets/config',
          authenticatedUid: 'user_alice',
        ),
        throwsA(isA<FirestoreSecurityException>()),
      );
      expect(
        () => gateway.setDocument(
          path: 'global_leaderboard/entry_1',
          data: {'score': 999},
          authenticatedUid: 'user_alice',
        ),
        throwsA(isA<FirestoreSecurityException>()),
      );
    });

    test('surfaces offline failure cleanly', () async {
      gateway.simulateOffline = true;
      expect(
        () => repository.getProfile(userId: 'user_alice'),
        throwsA(isA<ProfileRepositoryException>()),
      );
    });
  });
}
