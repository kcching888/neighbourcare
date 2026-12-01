import 'package:flutter/material.dart';

// Banner height used on every page (the Flutter default is 56).
const double kBrandBarHeight = 80;

class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7E57C2), Color(0xFF4527A0)],
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.home_rounded, color: Colors.white, size: size * 0.74),
          Transform.translate(
            offset: Offset(0, size * 0.08),
            child: Icon(
              Icons.favorite,
              color: const Color(0xFF2BB5A5),
              size: size * 0.26,
            ),
          ),
        ],
      ),
    );
  }
}

// Top banner shared by all pages: big back button, logo, then the title.
class BrandedAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  const BrandedAppBar({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
  });

  @override
  Size get preferredSize => Size.fromHeight(
        kBrandBarHeight + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    final canGoBack = Navigator.of(context).canPop();

    return AppBar(
      toolbarHeight: kBrandBarHeight,
      automaticallyImplyLeading: false,
      leadingWidth: canGoBack ? 72 : 0,
      titleSpacing: canGoBack ? 0 : 16,
      iconTheme: const IconThemeData(size: 32),
      actionsIconTheme: const IconThemeData(size: 32),
      leading: canGoBack
          ? IconButton(
              tooltip: 'Back',
              iconSize: 34,
              constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      title: Row(
        children: [
          const AppLogo(),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: actions,
      bottom: bottom,
    );
  }
}