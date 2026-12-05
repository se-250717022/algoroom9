typedef AuthUser = ({
  String uid,
  String? name,
  String? email,
  String? photoUrl,
  String? phone,
  bool hasGoogle,
  bool hasPhone,
});

enum AuthFailureReason {
  invalidPhone,
  tooManyRequests,
  invalidCode,
  expiredCode,
  accountConflict,
  cancelled,
  network,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.reason);

  final AuthFailureReason reason;
}

abstract interface class AuthRepository {
  Stream<bool> get signedIn;
  AuthUser? get user;
  Future<void> signInWithGoogle();

  /// Sends an SMS code. With [link] the verified number is attached to the
  /// signed-in account instead of signing in with a new one.
  Future<PhoneChallenge?> sendCode(String number, {bool link = false});

  /// Attaches a Google identity to the signed-in (for example phone) account.
  Future<void> linkGoogle();
  Future<void> signOut();
}

typedef PhoneChallenge = Future<void> Function(String code);

String? normalizePhoneNumber(String value) {
  var number = value.trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (RegExp(r'^05\d{9}$').hasMatch(number)) {
    number = '+90${number.substring(1)}';
  } else if (RegExp(r'^5\d{9}$').hasMatch(number)) {
    number = '+90$number';
  }
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number) ? number : null;
}

typedef CountryCode = ({String name, String iso, String dial});

const defaultCountry = (name: 'Türkiye', iso: 'TR', dial: '+90');

const countryCodes = <CountryCode>[
  defaultCountry,
  (name: 'Azerbaijan', iso: 'AZ', dial: '+994'),
  (name: 'Austria', iso: 'AT', dial: '+43'),
  (name: 'Belgium', iso: 'BE', dial: '+32'),
  (name: 'Bulgaria', iso: 'BG', dial: '+359'),
  (name: 'Canada', iso: 'CA', dial: '+1'),
  (name: 'Cyprus', iso: 'CY', dial: '+357'),
  (name: 'Denmark', iso: 'DK', dial: '+45'),
  (name: 'France', iso: 'FR', dial: '+33'),
  (name: 'Germany', iso: 'DE', dial: '+49'),
  (name: 'Greece', iso: 'GR', dial: '+30'),
  (name: 'Iran', iso: 'IR', dial: '+98'),
  (name: 'Iraq', iso: 'IQ', dial: '+964'),
  (name: 'Italy', iso: 'IT', dial: '+39'),
  (name: 'Kazakhstan', iso: 'KZ', dial: '+7'),
  (name: 'Netherlands', iso: 'NL', dial: '+31'),
  (name: 'Romania', iso: 'RO', dial: '+40'),
  (name: 'Russia', iso: 'RU', dial: '+7'),
  (name: 'Saudi Arabia', iso: 'SA', dial: '+966'),
  (name: 'Spain', iso: 'ES', dial: '+34'),
  (name: 'Sweden', iso: 'SE', dial: '+46'),
  (name: 'Switzerland', iso: 'CH', dial: '+41'),
  (name: 'Ukraine', iso: 'UA', dial: '+380'),
  (name: 'United Arab Emirates', iso: 'AE', dial: '+971'),
  (name: 'United Kingdom', iso: 'GB', dial: '+44'),
  (name: 'United States', iso: 'US', dial: '+1'),
];

/// Builds an E.164 number from a country dial code and what the user typed.
/// A number typed with a leading "+" is treated as already international.
String? buildPhoneNumber(String dial, String input) {
  final value = input.trim();
  if (value.startsWith('+')) return normalizePhoneNumber(value);
  final digits = value.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
  if (digits.isEmpty) return null;
  return normalizePhoneNumber('$dial$digits');
}
