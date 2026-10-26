import 'dart:async';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/firebase_auth_service.dart';
import '../services/firestore_service.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuthService _authService = FirebaseAuthService();
  final FirestoreService _firestoreService = FirestoreService();

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  StreamSubscription<UserModel?>? _authSubscription;

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    _currentUser = _authService.currentUser;
    _initAuthListener();
  }

  void _initAuthListener() {
    _authSubscription =
        _authService.authStateChanges.listen((UserModel? user) async {
      if (user != null) {
        _currentUser = await _firestoreService.getUser(user.uid) ?? user;
      } else {
        _currentUser = null;
      }
      _isLoading = false;
      notifyListeners();
    });
  }

  /// Attempts to restore previously persisted session
  Future<void> restoreSession() async {
    final user = await _authService.restoreSession();
    if (user != null) {
      _currentUser = await _firestoreService.getUser(user.uid) ?? user;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _cleanError(dynamic e) {
    String clean = e.toString();
    if (clean.contains('] ')) {
      clean = clean.split('] ').sublist(1).join('] ');
    } else if (clean.startsWith('Exception: ')) {
      clean = clean.substring('Exception: '.length);
    }
    return clean;
  }

  /// Sign in with email and password
  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user =
          await _authService.signInWithEmailAndPassword(email, password);
      _currentUser = await _firestoreService.getUser(user.uid) ?? user;

      // Log event to user's timeline
      await _firestoreService.addActivityLog(
        userId: user.uid,
        action: 'Login',
        details: 'User authenticated into NOVA mobile client',
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Registers user and writes document details
  Future<bool> signUp({
    String? username,
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.createUserWithEmailAndPassword(
        username: username,
        name: name,
        email: email,
        phone: phone,
        password: password,
      );

      await _firestoreService.saveUser(user);
      _currentUser = user;

      await _firestoreService.addActivityLog(
        userId: user.uid,
        action: 'Login',
        details:
            'New safety profile registered: ${user.name} (@${user.username})',
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Updates profile details (Username, Name, Email, Phone)
  Future<bool> updateProfile({
    String? username,
    required String name,
    String? email,
    required String phone,
  }) async {
    if (_currentUser == null) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _authService.updateProfile(
        username: username,
        name: name,
        email: email,
        phone: phone,
      );
      await _firestoreService.saveUser(updated);
      _currentUser = updated;

      await _firestoreService.addActivityLog(
        userId: updated.uid,
        action: 'Profile Updated',
        details:
            'Profile details updated: @${updated.username} (${updated.name}, ${updated.phone})',
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Reset Password Link requester
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Sign out current session
  Future<void> signOut() async {
    if (_currentUser != null) {
      await _firestoreService.addActivityLog(
        userId: _currentUser!.uid,
        action: 'Logout',
        details: 'User logged out and closed security session',
      );
    }
    _isLoading = true;
    notifyListeners();
    await _authService.signOut();
    _currentUser = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
