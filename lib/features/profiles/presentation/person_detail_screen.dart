import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../authentication/data/firebase_auth_repository.dart';
import '../data/firebase_profiles_repository.dart';
import 'profile_widgets.dart';

class PersonDetailScreen extends ConsumerWidget {
  const PersonDetailScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final person = ref.watch(personProvider(uid));
    final mine = ref.watch(authRepositoryProvider).value?.user?.uid == uid;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.listingProfile),
        actions: [
          if (mine)
            IconButton(
              tooltip: strings.editProfile,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/account/profile/edit'),
            ),
        ],
      ),
      body: SafeArea(
        child: person.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => StatusView(
            icon: Icons.cloud_off_outlined,
            title: strings.loadError,
            action: FilledButton(
              onPressed: () => ref.invalidate(personProvider(uid)),
              child: Text(strings.retry),
            ),
          ),
          data: (profile) => profile == null || !profile.completed && !mine
              ? StatusView(icon: Icons.person_off_outlined, title: strings.profileNotFound)
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Center(
                          child: ProfileAvatar(
                            name: profile.name,
                            photoUrl: profile.photoUrl,
                            radius: 52,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          profile.age == null
                              ? profile.name
                              : '${profile.name}, ${profile.age}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        if (profile.intent != null)
                          Center(
                            child: Chip(
                              label: Text(intentLabel(strings, profile.intent!)),
                            ),
                          ),
                        ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: Text(profile.city),
                        ),
                        const SizedBox(height: 8),
                        Text(profile.bio),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
