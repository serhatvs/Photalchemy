import 'package:photalchemy/core/storage/firestore_gateway.dart';

/// User profile metadata persisted in `/users/{userId}`.
///
/// Strictly enforces KVKK / PRIVACY.md data minimization: stores only minimal
/// account identity and notification consent, never location cells, GPS
/// coordinates, or photos.
class UserProfile {
  static const _allowedJsonFields = {
    'id',
    'email',
    'displayName',
    'isAnonymous',
    'notificationsEnabled',
  };

  UserProfile({
    required this.id,
    this.email,
    this.displayName,
    required this.isAnonymous,
    this.notificationsEnabled = false,
  }) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'User profile id must be nonempty');
    }
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final displayName = json['displayName'];
    final isAnonymous = json['isAnonymous'];
    final notificationsEnabled = json['notificationsEnabled'];

    if (!json.keys.every(_allowedJsonFields.contains) ||
        id is! String ||
        (json.containsKey('email') && email is! String) ||
        (json.containsKey('displayName') && displayName is! String) ||
        isAnonymous is! bool ||
        notificationsEnabled is! bool) {
      throw const FormatException(
        'Invalid, missing, or unexpected UserProfile fields',
      );
    }

    return UserProfile(
      id: id,
      email: email as String?,
      displayName: displayName as String?,
      isAnonymous: isAnonymous,
      notificationsEnabled: notificationsEnabled,
    );
  }

  final String id;
  final String? email;
  final String? displayName;
  final bool isAnonymous;
  final bool notificationsEnabled;

  UserProfile copyWith({
    String? email,
    String? displayName,
    bool? isAnonymous,
    bool? notificationsEnabled,
  }) {
    return UserProfile(
      id: id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (email != null) 'email': email,
        if (displayName != null) 'displayName': displayName,
        'isAnonymous': isAnonymous,
        'notificationsEnabled': notificationsEnabled,
      };
}

/// Exception thrown when profile persistence operations fail.
class ProfileRepositoryException implements Exception {
  const ProfileRepositoryException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'ProfileRepositoryException: $message';
}

/// Abstract contract for user-scoped profile storage (`/users/{userId}`).
abstract class ProfileRepository {
  Future<UserProfile?> getProfile({required String userId});

  Future<void> saveProfile({
    required String userId,
    required UserProfile profile,
  });

  Future<void> deleteProfile({required String userId});
}

/// Firestore-backed profile repository enforcing authenticated user access
/// and `firestore.rules` schema invariants (zero location data in Firestore).
class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({
    required this.gateway,
    required this.authenticatedUidProvider,
  });

  final FirestoreGateway gateway;
  final String? Function() authenticatedUidProvider;

  @override
  Future<UserProfile?> getProfile({required String userId}) async {
    try {
      final doc = await gateway.getDocument(
        path: 'users/$userId',
        authenticatedUid: authenticatedUidProvider(),
      );
      if (doc == null) return null;
      return UserProfile.fromJson(doc);
    } on FirestoreSecurityException catch (e) {
      throw ProfileRepositoryException(e.message, cause: e);
    }
  }

  @override
  Future<void> saveProfile({
    required String userId,
    required UserProfile profile,
  }) async {
    if (profile.id != userId) {
      throw const ProfileRepositoryException(
        'Profile id does not match target userId.',
      );
    }
    try {
      await gateway.setDocument(
        path: 'users/$userId',
        data: profile.toJson(),
        authenticatedUid: authenticatedUidProvider(),
      );
    } on FirestoreSecurityException catch (e) {
      throw ProfileRepositoryException(e.message, cause: e);
    }
  }

  @override
  Future<void> deleteProfile({required String userId}) async {
    try {
      await gateway.deleteDocument(
        path: 'users/$userId',
        authenticatedUid: authenticatedUidProvider(),
      );
    } on FirestoreSecurityException catch (e) {
      throw ProfileRepositoryException(e.message, cause: e);
    }
  }
}
