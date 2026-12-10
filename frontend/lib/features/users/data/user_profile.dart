class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    this.phone,
    this.fullName,
    this.avatarUrl,
    this.status,
    this.emailVerified = false,
    this.preferredCurrency,
    this.locale,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      fullName: json['fullName'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      status: json['status'] as String?,
      emailVerified: json['emailVerified'] as bool? ?? false,
      preferredCurrency: json['preferredCurrency'] as String?,
      locale: json['locale'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'email': email,
        'phone': phone,
        'fullName': fullName,
        'avatarUrl': avatarUrl,
        'status': status,
        'emailVerified': emailVerified,
        'preferredCurrency': preferredCurrency,
        'locale': locale,
      };

  final String id;
  final String email;
  final String? phone;
  final String? fullName;
  final String? avatarUrl;
  final String? status;
  final bool emailVerified;
  final String? preferredCurrency;
  final String? locale;

  String get initials {
    final source = (fullName == null || fullName!.trim().isEmpty)
        ? email
        : fullName!.trim();
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length.clamp(1, 2))
          .toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}
