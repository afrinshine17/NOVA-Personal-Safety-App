import 'dart:io';

class FirebaseStorageService {
  FirebaseStorageService();

  /// Mock Upload profile image and return visual placeholder URL
  Future<String> uploadProfileImage({
    required String userId,
    required File imageFile,
  }) async {
    await Future.delayed(const Duration(milliseconds: 800));
    return 'https://api.dicebear.com/7.x/adventurer/svg?seed=safety_user';
  }

  /// Mock Upload alert media files (audio recording, snapshots)
  Future<String> uploadAlertMedia({
    required String alertId,
    required File mediaFile,
    required String fileExtension,
  }) async {
    await Future.delayed(const Duration(milliseconds: 1000));
    return 'https://dummyimage.com/600x400/000/fff&text=Incident+Media';
  }
}
