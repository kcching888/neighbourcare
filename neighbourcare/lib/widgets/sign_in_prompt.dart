import 'package:flutter/material.dart';

import '../pages/login_page.dart';

/// Shows a friendly dialog prompting signed-out users to sign in before
/// saving personalized settings or bookmarks.
void promptSignInForPersonalization(
  BuildContext context, {
  String featureName = 'personalized settings',
}) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Sign in to personalize'),
        content: Text(
          'Create a free account or sign in to save your $featureName and sync them across devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LoginPage()));
            },
            child: const Text('Sign in'),
          ),
        ],
      );
    },
  );
}
