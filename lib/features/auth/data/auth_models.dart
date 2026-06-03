class AuthTokenResponse {
  const AuthTokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.accessTokenExpiresAt,
  });

  factory AuthTokenResponse.fromJson(Map<String, dynamic> json) {
    return AuthTokenResponse(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      tokenType: json['tokenType'] as String,
      accessTokenExpiresAt:
          DateTime.parse(json['accessTokenExpiresAt'] as String),
    );
  }

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final DateTime accessTokenExpiresAt;
}

class OtpSendResponse {
  const OtpSendResponse({
    required this.destination,
    required this.expiresInSeconds,
    this.devOtp,
  });

  factory OtpSendResponse.fromJson(Map<String, dynamic> json) {
    return OtpSendResponse(
      destination: json['destination'] as String,
      expiresInSeconds: json['expiresInSeconds'] as int,
      devOtp: json['devOtp'] as String?,
    );
  }

  final String destination;
  final int expiresInSeconds;
  final String? devOtp;
}

class OtpVerifyResponse {
  const OtpVerifyResponse({
    required this.verified,
    required this.verificationToken,
    this.tokens,
  });

  factory OtpVerifyResponse.fromJson(Map<String, dynamic> json) {
    return OtpVerifyResponse(
      verified: json['verified'] as bool,
      verificationToken: json['verificationToken'] as String,
      tokens: json['tokens'] == null
          ? null
          : AuthTokenResponse.fromJson(json['tokens'] as Map<String, dynamic>),
    );
  }

  final bool verified;
  final String verificationToken;
  final AuthTokenResponse? tokens;
}
