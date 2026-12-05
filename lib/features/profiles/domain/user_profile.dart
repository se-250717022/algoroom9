import '../../../core/domain/user_intent.dart';

export '../../../core/domain/user_intent.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.age,
    required this.city,
    required this.bio,
    required this.intent,
    this.photoUrl,
    this.completed = false,
  });

  final String uid;
  final String name;
  final int? age;
  final String city;
  final String bio;
  final UserIntent? intent;
  final String? photoUrl;
  final bool completed;

  /// A profile is complete only when every required field is filled in.
  static bool isComplete({
    required String name,
    required int? age,
    required String city,
    required String bio,
    required UserIntent? intent,
  }) =>
      name.trim().length >= 2 &&
      age != null &&
      age >= 18 &&
      age <= 99 &&
      city.trim().isNotEmpty &&
      bio.trim().length >= 10 &&
      intent != null;
}
