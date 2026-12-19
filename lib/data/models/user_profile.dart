class UserProfile {
  final String id;
  final String fullName;
  final String? phone;
  final String role;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawPhone = json['phone'];
    final phone = rawPhone == null ? null : '$rawPhone'.trim();
    return UserProfile(
      id: '${json['id'] ?? ''}',
      fullName: '${json['full_name'] ?? ''}',
      phone: phone == null || phone.isEmpty ? null : phone,
      role: '${json['role'] ?? 'user'}',
    );
  }
}
