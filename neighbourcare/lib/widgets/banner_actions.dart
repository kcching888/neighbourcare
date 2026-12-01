import 'package:flutter/material.dart';

import 'app_menu.dart';

// The only button in the banner's right corner: one large menu button.
// Notifications, settings, language and text size are all inside the menu.
List<Widget> bannerQuickActions(
  BuildContext context, {
  List<AppMenuItem> extraItems = const [],
}) {
  return [
    IconButton(
      tooltip: 'Menu',
      iconSize: 40,
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(minWidth: 64, minHeight: 72),
      icon: const Icon(Icons.menu),
      onPressed: () => showAppMenu(context, extraItems: extraItems),
    ),
  ];
}