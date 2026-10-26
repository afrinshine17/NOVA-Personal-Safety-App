import 'package:flutter_test/flutter_test.dart';
import 'package:nova/services/firebase_auth_service.dart';
import 'package:nova/utils/validators.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirebaseAuthService.resetForTesting();
  });

  group('Authentication Unit Tests', () {
    final authService = FirebaseAuthService();

    test('Valid demo credentials authenticate successfully (Alex Mercer)',
        () async {
      final user = await authService.signInWithEmailAndPassword(
        FirebaseAuthService.demoEmail,
        FirebaseAuthService.demoPassword,
      );
      expect(user.email, 'alex.mercer@safety.com');
      expect(user.name, 'Alex Mercer');
      expect(authService.currentUser?.uid, user.uid);
    });

    test('Rejects invalid password', () async {
      expect(
        () => authService.signInWithEmailAndPassword(
          FirebaseAuthService.demoEmail,
          'WrongPassword!',
        ),
        throwsA(contains('Invalid password')),
      );
    });

    test('Rejects non-existent email', () async {
      expect(
        () => authService.signInWithEmailAndPassword(
          'nonexistent@safety.com',
          'Password123!',
        ),
        throwsA(contains('No registered account')),
      );
    });

    test('Registers new user profile and prevents duplicate emails', () async {
      final email = 'user_${DateTime.now().millisecondsSinceEpoch}@safety.com';
      final user = await authService.createUserWithEmailAndPassword(
        name: 'Jane Doe',
        email: email,
        phone: '+1 555-4321',
        password: 'Password123!',
      );
      expect(user.name, 'Jane Doe');
      expect(user.email, email);

      // Duplicate registration attempt must fail
      expect(
        () => authService.createUserWithEmailAndPassword(
          name: 'Duplicate Jane',
          email: email,
          phone: '+1 555-9999',
          password: 'Password123!',
        ),
        throwsA(contains('already exists')),
      );
    });

    test('Updates user profile username, name, email, and phone', () async {
      await authService.signInWithEmailAndPassword(
        FirebaseAuthService.demoEmail,
        FirebaseAuthService.demoPassword,
      );

      final updated = await authService.updateProfile(
        username: 'alex_m_prime',
        name: 'Alexander Mercer',
        phone: '+1 555-9999',
      );

      expect(updated.username, 'alex_m_prime');
      expect(updated.name, 'Alexander Mercer');
      expect(updated.phone, '+1 555-9999');
      expect(authService.currentUser?.username, 'alex_m_prime');
    });

    test(
        'Rejects username conflicts when updated username belongs to another user',
        () async {
      // Create user 2
      final email2 =
          'user2_${DateTime.now().millisecondsSinceEpoch}@safety.com';
      await authService.createUserWithEmailAndPassword(
        username: 'special_hero',
        name: 'Special Hero',
        email: email2,
        phone: '+1 555-8888',
        password: 'Password123!',
      );

      // Sign in as Alex Mercer
      await authService.signInWithEmailAndPassword(
        FirebaseAuthService.demoEmail,
        FirebaseAuthService.demoPassword,
      );

      // Attempt to change username to 'special_hero'
      expect(
        () => authService.updateProfile(
          username: 'special_hero',
          name: 'Alex Mercer',
          phone: '+1 555-0199',
        ),
        throwsA(contains('already taken')),
      );
    });

    test('Supports signing in with either email or username', () async {
      // Sign in with username
      final user = await authService.signInWithEmailAndPassword(
        'alex_mercer',
        FirebaseAuthService.demoPassword,
      );
      expect(user.email, 'alex.mercer@safety.com');
      expect(user.username, isNotEmpty);
    });

    test('Sign out clears active session', () async {
      await authService.signInWithEmailAndPassword(
        FirebaseAuthService.demoEmail,
        FirebaseAuthService.demoPassword,
      );
      expect(authService.currentUser, isNotNull);

      await authService.signOut();
      expect(authService.currentUser, isNull);
    });

    test('Input validation rules reject invalid formats', () {
      expect(Validators.validateName(null), isNotNull);
      expect(Validators.validateName(''), isNotNull);
      expect(Validators.validateName('Al'), isNotNull);
      expect(Validators.validateName('Alex Mercer'), isNull);

      expect(Validators.validateEmail('invalid'), isNotNull);
      expect(Validators.validateEmail('alex.mercer@safety.com'), isNull);

      expect(Validators.validatePhone('123'), isNotNull);
      expect(Validators.validatePhone('+1 555-0199'), isNull);

      expect(Validators.validatePassword('123'), isNotNull);
      expect(Validators.validatePassword('Password123!'), isNull);

      expect(Validators.validateConfirmPassword('pass1', 'pass2'), isNotNull);
      expect(Validators.validateConfirmPassword('pass1', 'pass1'), isNull);
    });
  });
}
