import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import 'l10n/app_localizations.dart';
import 'pages/discover_calgary_page.dart';
import 'pages/login_page.dart';

import 'services/auth_service.dart';
import 'services/locale_provider.dart';
import 'services/font_size_provider.dart';
import 'services/user_preferences_service.dart';

import 'features/home/home_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://jvesmtshgajflaaxdxen.supabase.co',
    publishableKey: 'sb_publishable_1BOExDsqgxSmPv-RpJtNuw_5zvTl-A_',
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => FontSizeProvider()),
        ChangeNotifierProvider(create: (_) => UserPreferencesService()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localeProvider = context.watch<LocaleProvider>();
    final fontSizeProvider = context.watch<FontSizeProvider>();

    return MaterialApp(
      navigatorKey: navigatorKey,
      onGenerateTitle: (context) =>
          AppLocalizations.of(context)!.calgaryCommunityHub,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
        textTheme: GoogleFonts.notoSansTextTheme(),
        fontFamilyFallback: const ['AppFallbackFont', 'Roboto', 'sans-serif'],
        appBarTheme: const AppBarTheme(
          toolbarHeight: 80,
          iconTheme: IconThemeData(size: 32),
          actionsIconTheme: IconThemeData(size: 32),
        ),
      ),
      locale: localeProvider.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);

        // The phone's own accessibility font setting.
        final systemScale = mediaQuery.textScaler.scale(1);

        // The app's own setting: Normal = 1.0, Large = 1.3,
        // Extra Large = 1.6.
        final appScale = fontSizeProvider.scaleFactor;

        // Combine both settings. A user who already uses large system text
        // gets the benefit of both.
        final combinedScale = systemScale * appScale;

        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(combinedScale),
          ),
          child: InitWrapper(child: child ?? const SizedBox.shrink()),
        );
      },
      home: const HomeScreen(),
    );
  }
}

/// Keeps the screen-size initializer for compatibility, but no longer
/// overrides the user's chosen font size.
class InitWrapper extends StatefulWidget {
  final Widget child;

  const InitWrapper({super.key, required this.child});

  @override
  State<InitWrapper> createState() => _InitWrapperState();
}

class _InitWrapperState extends State<InitWrapper> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final screenWidth = MediaQuery.of(context).size.width;
        context.read<FontSizeProvider>().initForScreenSize(screenWidth);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
