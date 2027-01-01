import 'package:flutter/material.dart';

import '../../features/shell/main_shell.dart';
import '../theme/app_spacing.dart';

/// Shows a short message at the bottom of the screen, just above the floating
/// tab bar.
///
/// A default [SnackBar] floats at the bottom of its Scaffold, which on a tab
/// page is behind the bar and on a pushed page is over whatever action sits
/// there. Every toast in the app goes through here so the message always lands
/// in the same clear strip, above the bar and never on top of a control.
void showSwToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final navSpace = NavInsetScope.readOf(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(
          Insets.lg,
          0,
          Insets.lg,
          navSpace + Insets.md,
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}
