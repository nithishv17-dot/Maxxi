class AuthUser {
  final String id;
  final String name;
  final String email;
  final String authProvider;
  final int escalationStartHour;
  final bool hourlyNotificationsEnabled;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.authProvider = 'local',
    this.escalationStartHour = 16,
    this.hourlyNotificationsEnabled = false,
  });

  factory AuthUser.fromMap(Map<String, dynamic> map) {
    return AuthUser(
      id: (map['id'] ?? map['_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      authProvider: (map['authProvider'] ?? 'local').toString(),
      escalationStartHour: (map['escalationStartHour'] as num?)?.toInt() ?? 16,
      hourlyNotificationsEnabled:
          (map['hourlyNotificationsEnabled'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'authProvider': authProvider,
      'escalationStartHour': escalationStartHour,
      'hourlyNotificationsEnabled': hourlyNotificationsEnabled,
    };
  }
}
