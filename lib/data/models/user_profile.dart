/// Perfil de usuario sincronizado con Firebase Auth + RTDB (`/users/{uid}`).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    this.displayName = '',
    this.devices = const [],
    this.fcmToken,
  });

  final String uid;
  final String email;
  final String displayName;

  /// Lista de `deviceId` vinculados a la cuenta (`/users/{uid}/devices`).
  final List<String> devices;

  /// Token FCM guardado en RTDB para alertas push (Cloud Functions).
  final String? fcmToken;

  /// Primer dispositivo vinculado (o null si aún no se ha vinculado uno).
  String? get primaryDeviceId => devices.isEmpty ? null : devices.first;

  UserProfile copyWith({
    String? displayName,
    List<String>? devices,
    String? fcmToken,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      devices: devices ?? this.devices,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  /// RTDB: `/users/{uid}` → { displayName, email, devices: {id: true}, fcmToken }.
  factory UserProfile.fromMap(String uid, Map<String, dynamic>? map) {
    final Map<String, dynamic> m = map ?? <String, dynamic>{};
    final dynamic rawDevices = m['devices'];
    final List<String> deviceIds = <String>[];
    if (rawDevices is Map) {
      deviceIds.addAll(rawDevices.keys.cast<String>());
    } else if (rawDevices is List) {
      deviceIds.addAll(rawDevices.cast<String>());
    }
    return UserProfile(
      uid: uid,
      email: (m['email'] ?? '') as String,
      displayName: (m['displayName'] ?? '') as String,
      devices: deviceIds,
      fcmToken: m['fcmToken'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'displayName': displayName,
      'email': email,
      'devices': <String, bool>{
        for (final String id in devices) id: true,
      },
      if (fcmToken != null) 'fcmToken': fcmToken,
    };
  }
}
