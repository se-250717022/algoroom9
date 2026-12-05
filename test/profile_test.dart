import 'package:algoroom/features/profiles/domain/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool complete({
    String name = 'Deniz',
    int? age = 22,
    String city = 'Muğla',
    String bio = 'Sakin bir ev arıyorum.',
    UserIntent? intent = UserIntent.needsRoom,
  }) => UserProfile.isComplete(
    name: name,
    age: age,
    city: city,
    bio: bio,
    intent: intent,
  );

  test('A fully filled profile is complete', () => expect(complete(), isTrue));

  test('Any missing or invalid required field keeps it incomplete', () {
    expect(complete(name: ' '), isFalse);
    expect(complete(age: null), isFalse);
    expect(complete(age: 17), isFalse);
    expect(complete(city: ''), isFalse);
    expect(complete(bio: 'kısa'), isFalse);
    expect(complete(intent: null), isFalse);
  });
}
