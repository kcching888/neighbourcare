import 'package:flutter/material.dart';

import 'app_menu.dart';

// Notification bell + large menu button, shown in the banner on every page.
// Both have a 52-56 px tap area so they are easy to press on a phone.
List<Widget> bannerQuickActions(
  BuildContext context, {
  List<AppMenuItem> extraItems = const [],
}) {
  return [
    IconButton(
      tooltip: 'Notifications',
      iconSize: 32,
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
      icon: const Icon(Icons.notifications_outlined),
      onPressed: () => showNotificationsSheet(context),
    ),
    IconButton(
      tooltip: 'Menu',
      iconSize: 36,
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
      icon: const Icon(Icons.menu),
      onPressed: () => showAppMenu(context, extraItems: extraItems),
    ),
  ];
}