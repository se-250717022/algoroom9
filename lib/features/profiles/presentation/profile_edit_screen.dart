import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../authentication/data/firebase_auth_repository.dart';
import '../../authentication/domain/auth_repository.dart';
import '../../authentication/presentation/phone_verification_form.dart';
import '../data/firebase_profiles_repository.dart';
import '../domain/user_profile.dart';
import 'profile_widgets.dart';

class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _city = TextEditingController();
  final _bio = TextEditingController();
  UserIntent? _intent;
  bool _loaded = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _city.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _fill(UserProfile? profile, AuthUser? user) {
    if (_loaded) return;
    _loaded = true;
    // Google already knows the name; the profile document wins once it exists.
    _name.text = profile?.name.isNotEmpty == true
        ? profile!.name
        : user?.name ?? '';
    _age.text = profile?.age?.toString() ?? '';
    _city.text = profile?.city ?? '';
    _bio.text = profile?.bio ?? '';
    _intent = profile?.intent;
  }

  Future<void> _save(
    AppLocalizations strings,
    AuthUser user,
    FirebaseProfilesRepository repository,
    UserProfile? existing,
  ) async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await repository.save(
        UserProfile(
          uid: user.uid,
          name: _name.text,
          age: int.tryParse(_age.text.trim()),
          city: _city.text,
          bio: _bio.text,
          intent: _intent,
          photoUrl: user.photoUrl ?? existing?.photoUrl,
        ),
        email: user.email,
        phone: user.phone,
      );
      if (!mounted) return;
      // The router redirect leaves this page once the profile is complete.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/account');
      }
    } catch (_) {
      if (mounted) setState(() => _message = strings.profileSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _link(
    AppLocalizations strings,
    AuthRepository auth,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      if (mounted) setState(() => _message = strings.linkSuccess);
    } catch (error) {
      final text = authFailureMessage(
        strings,
        error,
        fallback: strings.linkFailed,
      );
      if (mounted && text.isNotEmpty) setState(() => _message = text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final auth = ref.watch(authRepositoryProvider).value;
    final repository = ref.watch(profilesRepositoryProvider).value;
    final profile = ref.watch(myProfileProvider);
    final user = auth?.user;
    final incomplete = profile.value?.completed != true;
    if (auth == null || repository == null || user == null || profile.isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.profileTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (profile.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.profileTitle)),
        body: StatusView(
          icon: Icons.cloud_off_outlined,
          title: strings.loadError,
          action: FilledButton(
            onPressed: () => ref.invalidate(myProfileProvider),
            child: Text(strings.retry),
          ),
        ),
      );
    }
    _fill(profile.value, user);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(incomplete ? strings.profileTitle : strings.editProfile),
        automaticallyImplyLeading: !incomplete,
        actions: [
          if (incomplete)
            IconButton(
              tooltip: strings.signOut,
              icon: const Icon(Icons.logout),
              onPressed: () => auth.signOut(),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: ProfileAvatar(
                    name: _name.text,
                    photoUrl: user.photoUrl ?? profile.value?.photoUrl,
                    radius: 44,
                  ),
                ),
                const SizedBox(height: 16),
                if (incomplete) ...[
                  Text(strings.profileIntro),
                  const SizedBox(height: 16),
                ],
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _name,
                        enabled: !_busy,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 60,
                        decoration: InputDecoration(labelText: strings.profileName),
                        validator: (v) => (v?.trim().length ?? 0) < 2
                            ? strings.profileRequired
                            : null,
                      ),
                      TextFormField(
                        controller: _age,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: InputDecoration(labelText: strings.profileAge),
                        validator: (v) {
                          final age = int.tryParse(v?.trim() ?? '');
                          return age == null || age < 18 || age > 99
                              ? strings.profileInvalidAge
                              : null;
                        },
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _city,
                        enabled: !_busy,
                        maxLength: 70,
                        decoration: InputDecoration(labelText: strings.profileCity),
                        validator: (v) => (v?.trim().isEmpty ?? true)
                            ? strings.profileRequired
                            : null,
                      ),
                      DropdownButtonFormField<UserIntent>(
                        initialValue: _intent,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: strings.profileIntent,
                        ),
                        items: [
                          for (final value in UserIntent.values)
                            DropdownMenuItem(
                              value: value,
                              child: Text(intentLabel(strings, value)),
                            ),
                        ],
                        onChanged: _busy ? null : (v) => setState(() => _intent = v),
                        validator: (v) =>
                            v == null ? strings.profileRequired : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _bio,
                        enabled: !_busy,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 500,
                        decoration: InputDecoration(labelText: strings.profileBio),
                        validator: (v) => (v?.trim().length ?? 0) < 10
                            ? strings.profileBioShort
                            : null,
                      ),
                    ],
                  ),
                ),
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _save(strings, user, repository, profile.value),
                  child: Text(strings.profileSave),
                ),
                if (_message case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(liveRegion: true, child: Text(message)),
                  ),
                const SizedBox(height: 28),
                Text(strings.signInMethods, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text('Google${user.email == null ? '' : ' · ${user.email}'}'),
                  trailing: user.hasGoogle
                      ? Text(strings.linked)
                      : TextButton(
                          onPressed: () => _link(strings, auth, auth.linkGoogle),
                          child: Text(strings.linkGoogle),
                        ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.phone_outlined),
                  title: Text(user.phone ?? strings.phoneNumber),
                  trailing: user.hasPhone
                      ? Text(strings.linked)
                      : TextButton(
                          onPressed: () => _linkPhone(strings, auth),
                          child: Text(strings.linkPhone),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _linkPhone(AppLocalizations strings, AuthRepository auth) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: PhoneVerificationForm(
            repository: auth,
            link: true,
            onDone: () => Navigator.of(context).pop(true),
          ),
        ),
      ),
    );
    if (done == true && mounted) setState(() => _message = strings.linkSuccess);
  }
}
