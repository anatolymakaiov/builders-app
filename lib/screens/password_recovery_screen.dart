import '../l10n/mobile_strings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    super.key,
    this.initialEmail = '',
    this.webFramed = false,
  });

  final String initialEmail;
  final bool webFramed;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final emailController = TextEditingController();
  bool loading = false;
  String channel = "email";

  @override
  void initState() {
    super.initState();
    emailController.text = widget.initialEmail;
  }

  void goBack() => Navigator.of(context).pop();

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  bool get isEmail => channel == "email";

  Future<void> sendReset() async {
    if (!isEmail) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mobileStrings(context).smsRecoveryUnavailable,
          ),
        ),
      );
      return;
    }

    final email = emailController.text.trim().toLowerCase();
    if (!RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$").hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mobileStrings(context).validEmailAddress)),
      );
      return;
    }

    setState(() => loading = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mobileStrings(context).passwordResetSent,
          ),
        ),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? "Could not send reset email")),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = Scaffold(
      backgroundColor: widget.webFramed ? Colors.transparent : null,
      appBar: AppBar(
        backgroundColor: widget.webFramed ? null : AppColors.navy,
        foregroundColor: widget.webFramed ? null : Colors.white,
        leadingWidth: 104,
        titleSpacing: 4,
        leading: TextButton.icon(
          onPressed: goBack,
          style: TextButton.styleFrom(
            foregroundColor: widget.webFramed ? AppColors.navy : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: const RoundedRectangleBorder(),
          ),
          icon: const Icon(Icons.arrow_back),
          label: Text(mobileStrings(context).back),
        ),
        title: Text(
          mobileStrings(context).passwordRecovery,
          maxLines: 2,
          style: const TextStyle(fontSize: 18, height: 1.15),
        ),
      ),
      body: StroykaScreenBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            StroykaSurface(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    mobileStrings(context).restoreAccess,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    mobileStrings(context).emailRecoveryHelp,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 18),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: "email",
                        icon: const Icon(Icons.mail_outline),
                        label: Text(mobileStrings(context).email),
                      ),
                      const ButtonSegment(
                        value: "phone",
                        icon: Icon(Icons.sms_outlined),
                        label: Text("SMS"),
                      ),
                    ],
                    selected: {channel},
                    onSelectionChanged: (value) {
                      setState(() => channel = value.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  StroykaInputField(
                    controller: emailController,
                    hintText: isEmail
                        ? mobileStrings(context).email
                        : mobileStrings(context).phone,
                    prefixIcon:
                        isEmail ? Icons.mail_outline : Icons.phone_outlined,
                  ),
                  if (!isEmail) ...[
                    const SizedBox(height: 8),
                    Text(
                      mobileStrings(context).smsUnavailable,
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  StroykaButton(
                    onPressed: loading ? null : sendReset,
                    child: loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(isEmail
                            ? mobileStrings(context).sendResetEmail
                            : mobileStrings(context).sendSms),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: loading ? null : goBack,
                    icon: const Icon(Icons.arrow_back),
                    label: Text(mobileStrings(context).backToSignIn),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return widget.webFramed
        ? content
        : StroykaBackground(
            asset: AppAssets.backgroundWorkersCity,
            child: content,
          );
  }
}
