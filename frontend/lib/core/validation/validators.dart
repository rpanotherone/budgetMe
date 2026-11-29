import 'dart:convert';

/// Client-side validation that mirrors the server rules, so users see the problem before a round trip.
/// Every function returns an inline message, or null when the value is fine. Messages are user-facing copy.

const String emailError = 'Enter a valid email address.';
const String phoneError =
    'Enter a valid phone number, for example +919876543210.';
const String passwordLengthError =
    'Password must be between 8 and 100 characters.';
const String passwordBytesError =
    'Password is too long. Use at most 72 bytes (accented letters, other scripts and emoji count as 2 to 4 each).';

/// Server limit: bcrypt only reads the first 72 BYTES of a password.
const int maxPasswordBytes = 72;
const int minPasswordChars = 8;
const int maxPasswordChars = 100;
const int maxNameCodePoints = 100;

final RegExp _email = RegExp(
  r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
);

/// An email address (required): one @, a dotted domain, no spaces.
String? validateEmail(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter your email address.';
  if (v.length > 254 || !_email.hasMatch(v)) return emailError;
  return null;
}

/// Normalises a phone number to E.164-ish (`+` and 8-15 digits). Separators (spaces, hyphens, dots, brackets)
/// are stripped; a bare 10-digit number starting 6-9 becomes `+91...`. Returns null when it is not a phone number.
String? normalizePhone(String? value) {
  final stripped = (value ?? '').replaceAll(RegExp(r'[\s\-.()]'), '');
  if (RegExp(r'^\+\d{8,15}$').hasMatch(stripped)) return stripped;
  if (RegExp(r'^[6-9]\d{9}$').hasMatch(stripped)) return '+91$stripped';
  return null;
}

/// Display-only grouping: `+919876543210` -> `+91 98765 43210` (India); other numbers are returned unchanged.
String formatPhoneDisplay(String? value) {
  final v = (value ?? '').trim();
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(v);
  return m == null ? v : '+91 ${m.group(1)} ${m.group(2)}';
}

/// Optional phone: empty is fine, anything else must normalise.
String? validatePhoneOptional(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return null;
  return normalizePhone(v) == null ? phoneError : null;
}

/// UTF-8 byte length of [password].
int passwordByteLength(String password) => utf8.encode(password).length;

/// Register / reset password: 8-100 characters AND at most 72 UTF-8 bytes.
String? validateNewPassword(String? value) {
  final v = value ?? '';
  final chars = v.runes.length;
  if (chars < minPasswordChars || chars > maxPasswordChars) {
    return passwordLengthError;
  }
  if (passwordByteLength(v) > maxPasswordBytes) return passwordBytesError;
  return null;
}

final RegExp _meaningful =
    RegExp(r'[\p{L}\p{N}\p{M}\p{S}\p{P}]', unicode: true);
final RegExp _control = RegExp(r'[\p{Cc}\p{Cf}]', unicode: true);

/// Full name (required): not blank, at most 100 code points, no control/format characters (zero-width etc.), and
/// at least one letter, digit, mark, symbol or punctuation character (Unicode-aware, so Devanagari/Tamil pass).
String? validateFullName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter your full name.';
  if (v.runes.length > maxNameCodePoints) {
    return 'Name must be at most $maxNameCodePoints characters.';
  }
  if (_control.hasMatch(v)) {
    return "Name can't contain control or invisible characters.";
  }
  if (!_meaningful.hasMatch(v)) {
    return 'Name must include at least one letter or digit.';
  }
  return null;
}

/// Server limit for a group name: 400 UTF-8 bytes (GroupValidator NameRules).
const int maxGroupNameBytes = 400;

/// Group name (required), mirroring the backend NameRules: not blank, 1-100 characters, no control/format
/// characters, at most 400 UTF-8 bytes.
String? validateGroupName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter a group name.';
  if (v.runes.length > maxNameCodePoints) {
    return 'Group name must be at most $maxNameCodePoints characters.';
  }
  if (_control.hasMatch(v)) {
    return "Group name can't contain control or invisible characters.";
  }
  if (utf8.encode(v).length > maxGroupNameBytes) {
    return 'Group name is too long. Use fewer or simpler characters.';
  }
  return null;
}

/// Category name (required), mirroring the backend NameRules like [validateGroupName]: not blank, 1-100
/// characters, no control/format characters, at most 400 UTF-8 bytes.
String? validateCategoryName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter a category name.';
  if (v.runes.length > maxNameCodePoints) {
    return 'Name must be at most $maxNameCodePoints characters.';
  }
  if (_control.hasMatch(v)) {
    return 'Name cannot contain control or invisible characters.';
  }
  if (utf8.encode(v).length > maxGroupNameBytes) {
    return 'Name is too long. Use fewer or simpler characters.';
  }
  return null;
}
