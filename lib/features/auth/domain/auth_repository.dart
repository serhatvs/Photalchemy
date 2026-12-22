import 'dart:async';

/// Authenticated user representation decoupled from Firebase SDK.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.isAnonymous,
  });

  final String id;
  final String? email;
  final String? displayName;
  final bool isAnonymous;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthUser &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          email == other.email &&
          displayName == other.displayName &&
          isAnonymous == other.isAnonymous;

  @override
  int get hashCode => Object.hash(id, email, displayName, isAnonymous);

  @override
  String toString() =>
      'AuthUser(id: $id, email: $email, isAnonymous: $isAnonymous)';
}

/// Abstract contract for user authentication.
///
/// Implemented by FirebaseAuthRepository (backend) and MockAuthRepository (test/preview).
abstract class AuthRepository {
  AuthUser? get currentUser;

  Stream<AuthUser?> authStateChanges();

  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) =>
      signInWithGoogle();

  Future<AuthUser> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) =>
      signInWithEmailAndPassword(email: email, password: password);

  Future<AuthUser> signInWithGoogle();

  Future<AuthUser> signInAnonymously();

  Future<void> sendPasswordResetEmail({required String email}) async {}

  Future<AuthUser> updateDisplayName(String displayName) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No signed-in user to update.');
    }
    return user;
  }

  Future<void> deleteAccount() => signOut();

  Future<void> signOut();
}

/// In-memory mock authentication repository for development and unit testing.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({AuthUser? initialUser})
      : _currentUser = initialUser,
        _controller = StreamController<AuthUser?>.broadcast() {
    if (initialUser != null) {
      _controller.add(initialUser);
    }
  }

  AuthUser? _currentUser;
  final StreamController<AuthUser?> _controller;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  @override
  Future<AuthUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
      throw ArgumentError('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw ArgumentError('Password must be at least 6 characters.');
    }
    final user = AuthUser(
      id: 'usr_google_123',
      email: trimmed,
      displayName: 'Master Alchemist',
      isAnonymous: false,
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<AuthUser> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    final user = const AuthUser(
      id: 'usr_google_123',
      email: 'alchemist@photalchemy.io',
      displayName: 'Master Alchemist',
      isAnonymous: false,
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<AuthUser> signInAnonymously() async {
    final user = const AuthUser(
      id: 'usr_anon_guest',
      email: null,
      displayName: 'Guest Alchemist',
      isAnonymous: true,
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
      throw ArgumentError('Please enter a valid email address.');
    }
  }

  @override
  Future<AuthUser> updateDisplayName(String displayName) async {
    final current = _currentUser;
    if (current == null) {
      throw StateError('No signed-in user to update.');
    }
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Display name cannot be empty.');
    }
    final updated = AuthUser(
      id: current.id,
      email: current.email,
      displayName: trimmed,
      isAnonymous: current.isAnonymous,
    );
    _currentUser = updated;
    _controller.add(updated);
    return updated;
  }

  @override
  Future<void> deleteAccount() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}
