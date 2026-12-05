import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/user_intent.dart';
import '../../authentication/data/firebase_auth_repository.dart';
import '../domain/user_profile.dart';

final profilesRepositoryProvider = FutureProvider<FirebaseProfilesRepository?>((
  ref,
) async {
  if (ref.watch(signedInProvider).value != true) return null;
  final auth = await ref.watch(authRepositoryProvider.future);
  final user = auth?.user;
  if (auth == null || user == null) return null;
  return FirebaseProfilesRepository(
    FirebaseFirestore.instanceFor(app: Firebase.app()),
    user.uid,
  );
});

/// The signed-in user's own profile. `null` data means no document yet.
final myProfileProvider = StreamProvider<UserProfile?>((ref) async* {
  final repository = await ref.watch(profilesRepositoryProvider.future);
  if (repository == null) {
    yield null;
    return;
  }
  yield* repository.watch(repository.uid);
});

final peopleProvider = StreamProvider.autoDispose<List<UserProfile>>((
  ref,
) async* {
  final repository = await ref.watch(profilesRepositoryProvider.future);
  if (repository != null) yield* repository.watchPeople();
});

final personProvider = StreamProvider.autoDispose.family<UserProfile?, String>((
  ref,
  uid,
) async* {
  final repository = await ref.watch(profilesRepositoryProvider.future);
  if (repository != null) yield* repository.watch(uid);
});

class FirebaseProfilesRepository {
  FirebaseProfilesRepository(this._db, this.uid);

  final FirebaseFirestore _db;
  final String uid;

  DocumentReference<Map<String, dynamic>> _profile(String id) =>
      _db.collection('profiles').doc(id);

  UserProfile? _parse(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null) return null;
    return UserProfile(
      uid: snapshot.id,
      name: data['name'] as String? ?? '',
      age: data['age'] as int?,
      city: data['city'] as String? ?? '',
      bio: data['bio'] as String? ?? '',
      intent: UserIntent.values
          .where((value) => value.name == data['intent'])
          .firstOrNull,
      photoUrl: data['photoUrl'] as String?,
      completed: data['profileCompleted'] == true,
    );
  }

  Stream<UserProfile?> watch(String id) => _profile(id).snapshots().map(_parse);

  /// Only completed profiles are ever listed.
  Stream<List<UserProfile>> watchPeople() => _db
      .collection('profiles')
      .where('profileCompleted', isEqualTo: true)
      .limit(200)
      .snapshots()
      .map(
        (query) =>
            [
              for (final doc in query.docs)
                if (_parse(doc) case final profile?) profile,
            ]..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            ),
      );

  Future<void> save(
    UserProfile profile, {
    String? email,
    String? phone,
  }) async {
    final ref = _profile(uid);
    final existing = await ref.get();
    final complete = UserProfile.isComplete(
      name: profile.name,
      age: profile.age,
      city: profile.city,
      bio: profile.bio,
      intent: profile.intent,
    );
    final batch = _db.batch();
    batch.set(ref, {
      'uid': uid,
      'name': profile.name.trim(),
      'age': profile.age,
      'city': profile.city.trim(),
      'bio': profile.bio.trim(),
      'intent': profile.intent?.name,
      'photoUrl': profile.photoUrl,
      'profileCompleted': complete,
      'createdAt': existing.exists
          ? existing.data()!['createdAt']
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Contact details stay in a document only the owner can read.
    batch.set(_db.collection('profilePrivate').doc(uid), {
      'email': email,
      'phone': phone,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}
