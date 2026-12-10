import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';

/// No legacy shell or registration widget mounts for a reserved Services UID.
class ServiceProviderUnavailable extends StatelessWidget {
  const ServiceProviderUnavailable({super.key, required this.onSignOut});

  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final strings = mobileStrings(context);
    return Scaffold(
      key: const ValueKey('service-provider-unavailable'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(strings.serviceProviderRole,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(strings.serviceProviderUnavailable,
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout),
                  label: Text(strings.logout),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
