import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../pages/client_profile_page.dart';
import 'app_logo.dart';
import 'app_menu.dart';
import 'banner_actions.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class TopBannerWidget extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  // The next three are kept so existing pages still compile. Language and
  // text size are now handled by the menu itself.
  final double fontScale;
  final ValueChanged<Locale>? onLanguageChanged;
  final ValueChanged<double>? onFontScaleChanged;

  final VoidCallback? onRefresh;
  final VoidCallback? onSignInPressed;
  final List<Widget>? extraActions;
  final bool isProvider;
  final VoidCallback? onProviderPortalPressed;

  const TopBannerWidget({
    super.key,
    required this.title,
    this.fontScale = 1.0,
    this.onLanguageChanged,
    this.onFontScaleChanged,
    this.onRefresh,
    this.onSignInPressed,
    this.isProvider = false,
    this.onProviderPortalPressed,
    this.extraActions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kBrandBarHeight);

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final authService = context.watch<AuthService>();
    final isSignedIn = authService.session != null;
    final loginName = authService.loginName ?? authService.email;
    final isWide = MediaQuery.sizeOf(context).width >= 600;

    final user = Supabase.instance.client.auth.currentUser;

    final bool showProviderIcon = isSignedIn &&
        (isProvider ||
            authService.isProvider ||
            user?.userMetadata?['role'] == 'provider' ||
            user?.userMetadata?['is_provider'] == true);

    // Page-specific actions live in the menu, so the banner stays uncrowded.
    final menuExtras = <AppMenuItem>[
      if (onRefresh != null)
        AppMenuItem(
          icon: Icons.refresh,
          label: AppLocalizations.of(context)!.refreshTooltip,
          onTap: onRefresh!,
        ),
      if (showProviderIcon && onProviderPortalPressed != null)
        AppMenuItem(
          icon: Icons.business_center_outlined,
          label: 'Provider portal',
          onTap: onProviderPortalPressed!,
        ),
    ];

    return AppBar(
      toolbarHeight: kBrandBarHeight,
      backgroundColor: kBrandBarColor,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      leadingWidth: canPop ? 60 : 0,
      titleSpacing: canPop ? 0 : 12,
      iconTheme: const IconThemeData(size: 32, color: Colors.white),
      actionsIconTheme: const IconThemeData(size: 32, color: Colors.white),
      leading: canPop
          ? IconButton(
              icon: const Icon(Icons.arrow_back, size: 34),
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(
                minWidth: 60,
                minHeight: 64,
              ),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      title: BannerTitle(title: title),
      actions: [
        // On wide screens the signed-in name and refresh stay visible too.
        if (isSignedIn && isWide)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ClientProfilePage(),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isProvider ? Icons.business : Icons.account_circle,
                          size: 30,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            loginName ??
                                AppLocalizations.of(context)!.signedInFallback,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (onRefresh != null && isWide)
          IconButton(
            icon: const Icon(Icons.refresh, size: 30),
            padding: const EdgeInsets.all(10),
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            tooltip: AppLocalizations.of(context)!.refreshTooltip,
            onPressed: onRefresh,
          ),
        if (extraActions != null)
          IconTheme.merge(
            data: const IconThemeData(color: Colors.white, size: 30),
            child: Row(mainAxisSize: MainAxisSize.min, children: extraActions!),
          ),
        ...bannerQuickActions(context, extraItems: menuExtras),
        const SizedBox(width: 4),
      ],
    );
  }
}