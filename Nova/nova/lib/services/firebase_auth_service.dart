import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

/// Demonstration / Offline Authentication Service for NOVA.
///
/// Implements credential verification, duplicate email and username prevention,
/// persistent account registry with SharedPreferences, session persistence,
/// and editable profile management without requiring external Firebase credentials.
class FirebaseAuthService {
  // Demonstration user registry: email (lowercase) -> { user: UserModel, password: String }
  static final Map<String, Map<String, dynamic>> _registeredAccounts = {};

  static UserModel? _currentUser;
  static bool _sessionRestored = false;
  static bool _accountsLoaded = false;

  static final StreamController<UserModel?> _mockAuthStateController =
      StreamController<UserModel?>.broadcast();

  static const String demoEmail = 'alex.mercer@safety.com';
  static const String demoPassword = 'Password123!';
  static const String demoName = 'Alex Mercer';
  static const String demoUsername = 'alex_mercer';

  UserModel? get currentUser => _currentUser;

  Stream<UserModel?> get authStateChanges {
    return () async* {
      yield _currentUser;
      yield* _mockAuthStateController.stream;
    }();
  }

  FirebaseAuthService() {
    _ensureAccountsLoaded().then((_) => _restoreSession());
  }

  static void resetForTesting() {
    _accountsLoaded = false;
    _sessionRestored = false;
    _currentUser = null;
    _registeredAccounts.clear();
    _registeredAccounts[demoEmail.toLowerCase()] = {
      'user': UserModel(
        uid: 'mock_uid_123',
        username: demoUsername,
        name: demoName,
        email: demoEmail,
        phone: '+1 555-0199',
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
      ),
      'password': demoPassword,
    };
  }

  static Future<void> _ensureAccountsLoaded() async {
    if (_accountsLoaded) return;
    _accountsLoaded = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final accountsRaw = prefs.getString('nova_registered_accounts');
      if (accountsRaw != null && accountsRaw.isNotEmpty) {
        final Map<String, dynamic> decoded = jsonDecode(accountsRaw);
        _registeredAccounts.clear();
        decoded.forEach((emailKey, data) {
          final map = Map<String, dynamic>.from(data);
          final userMap = Map<String, dynamic>.from(map['user']);
          _registeredAccounts[emailKey] = {
            'user': UserModel.fromJson(userMap),
            'password': map['password'] as String? ?? 'Password123!',
          };
        });
      }
    } catch (_) {}

    // Ensure default demo account exists if registry is empty
    if (!_registeredAccounts.containsKey(demoEmail.toLowerCase())) {
      _registeredAccounts[demoEmail.toLowerCase()] = {
        'user': UserModel(
          uid: 'mock_uid_123',
          username: demoUsername,
          name: demoName,
          email: demoEmail,
          phone: '+1 555-0199',
          createdAt: DateTime.now().subtract(const Duration(days: 30)),
        ),
        'password': demoPassword,
      };
    }
  }

  static Future<void> _persistAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serializable = <String, dynamic>{};
      _registeredAccounts.forEach((k, v) {
        final u = v['user'] as UserModel;
        serializable[k] = {
          'user': u.toJson(),
          'password': v['password'],
        };
      });
      await prefs.setString(
          'nova_registered_accounts', jsonEncode(serializable));
    } catch (_) {}
  }

  /// Restores session from SharedPreferences on app startup
  Future<UserModel?> restoreSession() async {
    await _ensureAccountsLoaded();
    return _restoreSession();
  }

  Future<UserModel?> _restoreSession() async {
    if (_sessionRestored && _currentUser != null) return _currentUser;
    _sessionRestored = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUserJson = prefs.getString('nova_active_session_user');
      if (savedUserJson != null) {
        final map = jsonDecode(savedUserJson) as Map<String, dynamic>;
        _currentUser = UserModel.fromJson(map);
        _mockAuthStateController.add(_currentUser);
        return _currentUser;
      }
    } catch (_) {}
    return null;
  }

  /// Method to sign in with email/username and password
  Future<UserModel> signInWithEmailAndPassword(
      String emailOrUsername, String password) async {
    await _ensureAccountsLoaded();
    await Future.delayed(const Duration(milliseconds: 300));

    final normalized = emailOrUsername.trim().toLowerCase();

    // Check by email or by username
    String? matchedEmailKey;
    if (_registeredAccounts.containsKey(normalized)) {
      matchedEmailKey = normalized;
    } else {
      for (final entry in _registeredAccounts.entries) {
        final user = entry.value['user'] as UserModel;
        if (user.username.toLowerCase() == normalized) {
          matchedEmailKey = entry.key;
          break;
        }
      }
    }

    if (matchedEmailKey == null) {
      throw 'No registered account found for "$emailOrUsername". Please register first.';
    }

    final account = _registeredAccounts[matchedEmailKey]!;
    if (account['password'] != password) {
      throw 'Invalid password. Please verify your credentials.';
    }

    _currentUser = account['user'] as UserModel;
    _mockAuthStateController.add(_currentUser);

    // Persist session
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'nova_active_session_user',
        jsonEncode(_currentUser!.toJson()),
      );
    } catch (_) {}

    return _currentUser!;
  }

  /// Method to register a new user profile
  Future<UserModel> createUserWithEmailAndPassword({
    String? username,
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    await _ensureAccountsLoaded();
    await Future.delayed(const Duration(milliseconds: 400));

    final normalizedEmail = email.trim().toLowerCase();
    if (_registeredAccounts.containsKey(normalizedEmail)) {
      throw 'An account already exists for "$email". Please log in instead.';
    }

    final effectiveUsername = (username != null && username.trim().isNotEmpty)
        ? username.trim()
        : name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');

    // Check username uniqueness
    for (final entry in _registeredAccounts.entries) {
      final existingUser = entry.value['user'] as UserModel;
      if (existingUser.username.toLowerCase() ==
          effectiveUsername.toLowerCase()) {
        throw 'Username "@$effectiveUsername" is already in use. Please select another username.';
      }
    }

    final newUid = 'mock_uid_${DateTime.now().millisecondsSinceEpoch}';
    final newUser = UserModel(
      uid: newUid,
      username: effectiveUsername,
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      createdAt: DateTime.now(),
    );

    _registeredAccounts[normalizedEmail] = {
      'user': newUser,
      'password': password,
    };

    await _persistAccounts();

    _currentUser = newUser;
    _mockAuthStateController.add(_currentUser);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'nova_active_session_user',
        jsonEncode(_currentUser!.toJson()),
      );
    } catch (_) {}

    return _currentUser!;
  }

  /// Update current user's profile details (Username, Name, Email, Phone)
  Future<UserModel> updateProfile({
    String? username,
    required String name,
    String? email,
    required String phone,
  }) async {
    await _ensureAccountsLoaded();
    if (_currentUser == null) throw 'No authenticated user session found.';

    final current = _currentUser!;
    final newUsername = (username != null && username.trim().isNotEmpty)
        ? username.trim()
        : current.username;
    final newName = name.trim();
    final newEmail = (email != null && email.trim().isNotEmpty)
        ? email.trim()
        : current.email;
    final newPhone = phone.trim();

    // Check username conflict with OTHER accounts
    for (final entry in _registeredAccounts.entries) {
      final otherUser = entry.value['user'] as UserModel;
      if (otherUser.uid != current.uid &&
          otherUser.username.toLowerCase() == newUsername.toLowerCase()) {
        throw 'Username "@$newUsername" is already taken. Please choose another username.';
      }
    }

    // Check email conflict with OTHER accounts
    final normalizedNewEmail = newEmail.toLowerCase();
    final normalizedOldEmail = current.email.toLowerCase();
    if (normalizedNewEmail != normalizedOldEmail) {
      if (_registeredAccounts.containsKey(normalizedNewEmail)) {
        throw 'Email "$newEmail" is already associated with another account.';
      }
    }

    final updated = current.copyWith(
      username: newUsername,
      name: newName,
      email: newEmail,
      phone: newPhone,
    );

    // Update in-memory registry
    final existingPassword =
        _registeredAccounts[normalizedOldEmail]?['password'] ?? 'Password123!';

    if (normalizedNewEmail != normalizedOldEmail) {
      _registeredAccounts.remove(normalizedOldEmail);
    }
    _registeredAccounts[normalizedNewEmail] = {
      'user': updated,
      'password': existingPassword,
    };

    _currentUser = updated;
    await _persistAccounts();

    _mockAuthStateController.add(_currentUser);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'nova_active_session_user',
        jsonEncode(_currentUser!.toJson()),
      );
    } catch (_) {}

    return _currentUser!;
  }

  /// Requests password reset email link
  Future<void> sendPasswordResetEmail(String email) async {
    await _ensureAccountsLoaded();
    await Future.delayed(const Duration(milliseconds: 300));
    final normalizedEmail = email.trim().toLowerCase();
    if (!_registeredAccounts.containsKey(normalizedEmail)) {
      throw 'No account found with email "$email".';
    }
  }

  /// Sign out current session and notify stream
  Future<void> signOut() async {
    _currentUser = null;
    _mockAuthStateController.add(null);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nova_active_session_user');
    } catch (_) {}
  }
}
