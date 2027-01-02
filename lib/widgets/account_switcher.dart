import 'dart:typed_data';

import '../l10n/mobile_strings.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../services/multi_account_service.dart';
import 'app_cached_image.dart';

Future<void> showAccountSwitcher(
  BuildContext context, {
  required bool web,
  required Future<void> Function() onCreateNewAccount,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final content = _AccountSwitcher(
    web: web,
    onCreateNewAccount: onCreateNewAccount,
  );
  if (web) {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
          child: content,
        ),
      ),
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(child: content),
    );
  }
}

class AccountIdentityButton extends StatelessWidget {
  const AccountIdentityButton({
    super.key,
    required this.name,
    required this.onPressed,
    this.avatarUrl = '',
    this.avatar,
    this.isEmployer = false,
  });

  final String name;
  final String avatarUrl;
  final Future<Uint8List?>? avatar;
  final bool isEmployer;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final foregroundColor =
        Theme.of(context).appBarTheme.foregroundColor ??
        IconTheme.of(context).color;
    return Semantics(
      button: true,
      label: 'Switch account, $name',
      child: ConstrainedBox(
        key: const ValueKey('account-identity-switcher'),
        constraints: const BoxConstraints(maxWidth: 190, minHeight: 44),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (avatar != null)
                    FutureBuilder<Uint8List?>(
                      future: avatar,
                      builder: (_, snap) => snap.data == null
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ClipOval(
                                child: Image.memory(
                                  snap.data!,
                                  width: 28,
                                  height: 28,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                    ),
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foregroundColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down,
                    color: foregroundColor,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CurrentAccountIdentityButton extends StatelessWidget {
  const CurrentAccountIdentityButton({
    super.key,
    required this.fallbackName,
    required this.isEmployer,
    required this.onPressed,
  });

  final String fallbackName;
  final bool isEmployer;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnapshot) {
        final uid = authSnapshot.data?.uid;
        if (uid == null) {
          return AccountIdentityButton(
            name: fallbackName,
            isEmployer: isEmployer,
            onPressed: onPressed,
          );
        }
        return _WarmLinkedAccounts(
          key: ValueKey(uid),
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            key: ValueKey(uid),
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .snapshots(),
            builder: (context, profileSnapshot) {
              final data =
                  profileSnapshot.data?.data() ?? const <String, dynamic>{};
              final name = _firstText(
                data,
                isEmployer
                    ? const ['companyName', 'name', 'displayName', 'username']
                    : const ['name', 'fullName', 'displayName', 'username'],
              );
              return AccountIdentityButton(
                name: name.isEmpty ? fallbackName : name,
                isEmployer: isEmployer,
                onPressed: onPressed,
              );
            },
          ),
        );
      },
    );
  }

  String _firstText(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }
}

class _WarmLinkedAccounts extends StatefulWidget {
  const _WarmLinkedAccounts({super.key, required this.child});
  final Widget child;
  @override
  State<_WarmLinkedAccounts> createState() => _WarmLinkedAccountsState();
}

class _WarmLinkedAccountsState extends State<_WarmLinkedAccounts> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || MultiAccountState.switchTargetUid.value != null) return;
      try {
        await MultiAccountService().linkedAccounts();
      } catch (_) {
        // The switcher retries on demand.
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _AccountSwitcher extends StatefulWidget {
  const _AccountSwitcher({required this.web, required this.onCreateNewAccount});

  final bool web;
  final Future<void> Function() onCreateNewAccount;

  @override
  State<_AccountSwitcher> createState() => _AccountSwitcherState();
}

class _AccountSwitcherState extends State<_AccountSwitcher> {
  final service = MultiAccountService();
  late Future<List<LinkedAccountIdentity>> accounts;
  bool busy = false;
  String? error;
  List<LinkedAccountIdentity> loadedAccounts = const [];
  int loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    accounts = _loadAccounts();
    MultiAccountState.revision.addListener(_handleAccountStateChange);
  }

  @override
  void dispose() {
    MultiAccountState.revision.removeListener(_handleAccountStateChange);
    super.dispose();
  }

  void _handleAccountStateChange() {
    if (!mounted || busy) return;
    setState(() => accounts = _loadAccounts());
  }

  Future<List<LinkedAccountIdentity>> _loadAccounts() async {
    final generation = ++loadGeneration;
    final loaded = await service.linkedAccounts().timeout(
      const Duration(seconds: 9),
    );
    if (generation == loadGeneration) loadedAccounts = loaded;
    return loaded;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  mobileStrings(context).switchAccount,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: mobileStrings(context).close,
                onPressed: busy ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: FutureBuilder<List<LinkedAccountIdentity>>(
              future: accounts,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    heightFactor: 2,
                    child: CircularProgressIndicator(),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    heightFactor: 1.5,
                    child: TextButton.icon(
                      onPressed: () =>
                          setState(() => accounts = _loadAccounts()),
                      icon: const Icon(Icons.refresh),
                      label: Text(mobileStrings(context).accountsLoadError),
                    ),
                  );
                }
                final items = snapshot.data ?? const [];
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final account = items[index];
                    final current = isCurrentLinkedAccount(
                      FirebaseAuth.instance.currentUser?.uid,
                      account.uid,
                    );
                    return ListTile(
                      enabled: !busy,
                      onTap: current ? null : () => _switch(account.uid),
                      leading:
                          account.avatarBytes != null &&
                              account.isServiceProvider
                          ? ClipOval(
                              child: Image.memory(
                                account.avatarBytes!,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const CircleAvatar(
                                      radius: 24,
                                      child: Icon(Icons.handyman_outlined),
                                    ),
                              ),
                            )
                          : AppCachedCircleAvatar(
                              imageUrl: account.avatarUrl,
                              fallbackIcon: account.isServiceProvider
                                  ? Icons.handyman_outlined
                                  : account.isEmployer
                                  ? Icons.business_outlined
                                  : Icons.person_outline,
                              radius: 24,
                            ),
                      title: Text(
                        account.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        [
                          if (account.username.isNotEmpty)
                            '@${account.username}',
                          if (account.isServiceProvider)
                            mobileStrings(context).serviceProviderRole
                          else
                            account.isEmployer ? 'Employer' : 'Worker',
                        ].join(' · '),
                      ),
                      trailing: current
                          ? const Icon(Icons.check_circle, color: Colors.blue)
                          : const Icon(Icons.chevron_right),
                    );
                  },
                );
              },
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(color: Colors.red)),
          ],
          const Divider(height: 24),
          OutlinedButton.icon(
            onPressed: busy ? null : _showAddAccount,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: Text(mobileStrings(context).addAnotherAccount),
          ),
        ],
      ),
    );
  }

  Future<void> _switch(String uid) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      await service.switchTo(uid);
      if (mounted) Navigator.pop(context);
    } catch (switchError) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _switchErrorMessage(switchError);
        });
      }
    }
  }

  Future<void> _showAddAccount() async {
    if (busy) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mobileStrings(dialogContext).addAnotherAccount),
        content: Text(mobileStrings(dialogContext).accountLinkPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'existing'),
            child: Text(mobileStrings(dialogContext).loginExisting),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'new'),
            child: Text(mobileStrings(dialogContext).createNewAccount),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'existing') {
      setState(() => busy = true);
      try {
        await _linkExisting();
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }
    setState(() => busy = true);
    try {
      await widget.onCreateNewAccount();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Could not start account creation. Please try again.';
        });
      }
    }
  }

  Future<void> _linkExisting() async {
    final email = TextEditingController();
    final password = TextEditingController();
    String? dialogError;
    var submitting = false;
    final linked = await showDialog<LinkedAccountIdentity>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(mobileStrings(context).loginExisting),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: email,
                  enabled: !submitting,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).email,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  enabled: !submitting,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: mobileStrings(context).password,
                  ),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 12),
                  Text(dialogError!, style: const TextStyle(color: Colors.red)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogContext),
              child: Text(mobileStrings(context).cancel),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        final identity = await service.linkExistingAccount(
                          email: email.text,
                          password: password.text,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, identity);
                        }
                      } on FirebaseAuthException catch (authError) {
                        setDialogState(() {
                          submitting = false;
                          dialogError =
                              authError.code == 'wrong-password' ||
                                  authError.code == 'invalid-credential'
                              ? 'Email or password is incorrect.'
                              : authError.message ??
                                    'Could not authenticate this account.';
                        });
                      } catch (_) {
                        setDialogState(() {
                          submitting = false;
                          dialogError =
                              'Could not link this account. Please try again.';
                        });
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(mobileStrings(context).logInAndLink),
            ),
          ],
        ),
      ),
    );
    email.dispose();
    password.dispose();
    if (linked != null && mounted) {
      loadGeneration++;
      final merged = mergeLinkedAccountIdentity(loadedAccounts, linked);
      setState(() {
        loadedAccounts = merged;
        accounts = Future.value(merged);
        error = null;
      });
      try {
        final refreshed = await _loadAccounts();
        if (mounted) {
          setState(() => accounts = Future.value(refreshed));
        }
      } catch (_) {
        // The authoritative link succeeded; retain its returned safe identity.
      }
    }
  }

  String _switchErrorMessage(Object error) {
    final code = error is FirebaseFunctionsException
        ? error.code
        : error is FirebaseAuthException
        ? error.code
        : '';
    final serverMessage = error is FirebaseFunctionsException
        ? error.message?.trim() ?? ''
        : '';
    return switch (code) {
      'permission-denied' =>
        'This account is no longer linked to your current account.',
      'unauthenticated' ||
      'user-token-expired' => 'Your session expired. Please sign in again.',
      'failed-precondition' when serverMessage.isNotEmpty => serverMessage,
      'user-disabled' => 'This account is currently unavailable.',
      'network-request-failed' ||
      'unavailable' => 'Check your internet connection and try again.',
      'account-switch-target-mismatch' =>
        'The requested account could not be activated.',
      _ => 'Could not switch account. Please try again.',
    };
  }
}
