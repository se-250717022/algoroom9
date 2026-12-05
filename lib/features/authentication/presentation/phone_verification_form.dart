import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/auth_repository.dart';

const resendCooldownSeconds = 60;

String authFailureMessage(
  AppLocalizations strings,
  Object error, {
  required String fallback,
}) {
  if (error is! AuthFailure) return fallback;
  return switch (error.reason) {
    AuthFailureReason.invalidPhone => strings.invalidPhone,
    AuthFailureReason.tooManyRequests => strings.tooManyRequests,
    AuthFailureReason.invalidCode => strings.codeFailed,
    AuthFailureReason.expiredCode => strings.codeExpired,
    AuthFailureReason.accountConflict => strings.accountConflict,
    AuthFailureReason.network => strings.networkError,
    AuthFailureReason.cancelled => '',
    AuthFailureReason.unknown => fallback,
  };
}

/// Phone number entry, SMS code entry and resend cooldown. With [link] the
/// number is attached to the signed-in account and [onDone] is called.
class PhoneVerificationForm extends StatefulWidget {
  const PhoneVerificationForm({
    super.key,
    required this.repository,
    this.enabled = true,
    this.link = false,
    this.onDone,
  });

  final AuthRepository? repository;
  final bool enabled;
  final bool link;
  final VoidCallback? onDone;

  @override
  State<PhoneVerificationForm> createState() => _PhoneVerificationFormState();
}

class _PhoneVerificationFormState extends State<PhoneVerificationForm> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  CountryCode _country = defaultCountry;
  PhoneChallenge? _challenge;
  String? _number;
  Timer? _timer;
  int _cooldown = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = resendCooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _cooldown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _cooldown = 0);
        return;
      }
      setState(() => _cooldown--);
    });
  }

  Future<void> _send(AppLocalizations strings, String number) async {
    final repository = widget.repository;
    if (repository == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sent = await repository.sendCode(number, link: widget.link);
      if (!mounted) return;
      if (sent == null) {
        // Automatic verification on Android already finished the work.
        widget.onDone?.call();
        return;
      }
      setState(() {
        _challenge = sent;
        _number = number;
        _code.clear();
      });
      _startCooldown();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = authFailureMessage(
            strings,
            error,
            fallback: strings.smsFailed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify(AppLocalizations strings) async {
    final challenge = _challenge;
    if (challenge == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await challenge(_code.text);
      if (mounted) widget.onDone?.call();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = authFailureMessage(
            strings,
            error,
            fallback: strings.codeFailed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final active = widget.enabled && widget.repository != null && !_busy;
    final challenge = _challenge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Form(
          key: _form,
          child: challenge == null
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 132,
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('country'),
                        initialValue: _country.iso,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: strings.countryCode,
                        ),
                        selectedItemBuilder: (context) => [
                          for (final c in countryCodes)
                            Text(
                              '${c.iso} ${c.dial}',
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                        items: [
                          for (final c in countryCodes)
                            DropdownMenuItem(
                              value: c.iso,
                              child: Text('${c.name} ${c.dial}'),
                            ),
                        ],
                        onChanged: active
                            ? (iso) => setState(
                                () => _country = countryCodes.firstWhere(
                                  (c) => c.iso == iso,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('phone'),
                        controller: _phone,
                        enabled: active,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [
                          AutofillHints.telephoneNumberNational,
                        ],
                        decoration: InputDecoration(
                          labelText: strings.phoneNumber,
                          hintText: '5XX XXX XX XX',
                        ),
                        validator: (value) =>
                            buildPhoneNumber(_country.dial, value ?? '') == null
                            ? strings.invalidPhone
                            : null,
                      ),
                    ),
                  ],
                )
              : TextFormField(
                  key: const ValueKey('sms-code'),
                  controller: _code,
                  enabled: active,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: strings.smsCode,
                    helperText: _number,
                  ),
                  validator: (value) =>
                      (value?.length ?? 0) != 6 ? strings.invalidCode : null,
                ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: !active
              ? null
              : () {
                  if (!_form.currentState!.validate()) return;
                  if (challenge != null) {
                    _verify(strings);
                  } else {
                    _send(
                      strings,
                      buildPhoneNumber(_country.dial, _phone.text)!,
                    );
                  }
                },
          child: Text(challenge == null ? strings.sendSms : strings.verifyCode),
        ),
        if (challenge != null) ...[
          TextButton(
            onPressed: !active || _cooldown > 0
                ? null
                : () => _send(strings, _number!),
            child: Text(
              _cooldown > 0
                  ? '${strings.resendCode} (${_cooldown}s)'
                  : strings.resendCode,
            ),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    _timer?.cancel();
                    setState(() {
                      _challenge = null;
                      _cooldown = 0;
                      _error = null;
                      _code.clear();
                    });
                  },
            child: Text(strings.changeNumber),
          ),
        ],
        if (_error case final error? when error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }
}
