class UserProfile {
  const UserProfile({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
  });

  final String userId;
  final String email;
  final String fullName;
  final String role;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        userId: (json['userId'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        fullName: (json['fullName'] ?? '').toString(),
        role: (json['role'] ?? '').toString().toUpperCase(),
      );
}