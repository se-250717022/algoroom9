import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../../l10n/app_localizations.dart';
import '../data/firebase_profiles_repository.dart';
import 'profile_widgets.dart';

/// Real people: only users who finished their profile are listed.
class PeopleFeed extends ConsumerWidget {
  const PeopleFeed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final people = ref.watch(peopleProvider);
    return people.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => StatusView(
        icon: Icons.cloud_off_outlined,
        title: strings.loadError,
        action: FilledButton(
          onPressed: () => ref.invalidate(peopleProvider),
          child: Text(strings.retry),
        ),
      ),
      data: (rows) => rows.isEmpty
          ? StatusView(icon: Icons.people_outline, title: strings.peopleEmpty)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final row = rows[index];
                return Card(
                  child: ListTile(
                    leading: ProfileAvatar(
                      name: row.name,
                      photoUrl: row.photoUrl,
                    ),
                    title: Text(
                      row.age == null ? row.name : '${row.name}, ${row.age}',
                    ),
                    subtitle: Text(
                      '${row.intent == null ? '' : intentLabel(strings, row.intent!)}\n${row.city}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/account/people/${row.uid}'),
                  ),
                );
              },
            ),
    );
  }
}
