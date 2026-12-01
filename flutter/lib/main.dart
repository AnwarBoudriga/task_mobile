import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/strings.dart';
import 'theme/app_colors.dart';
import 'data/task_store.dart';
import 'widgets/common.dart';
import 'screens/auth_page.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initLang();
  runApp(const MyApp());
  store.bootstrap(); // restores the saved login (if any); AuthGate reacts to the result
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: appLang,
        builder: (context, lang, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (_) => tr('app.name'),
          // Arabic switches the whole app to right-to-left automatically (Directionality comes from the locale)
          locale: Locale(lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(useMaterial3: true, colorSchemeSeed: kPurple, scaffoldBackgroundColor: Colors.transparent),
          // The key rebuilds every screen when the language changes
          home: KeyedSubtree(key: ValueKey(lang), child: const AuthGate()),
        ),
      );
}

/// Splash while the saved login is checked, then login screen or the app.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          switch (store.authStatus) {
            case AuthStatus.unknown:
              return const Scaffold(body: Bg(child: Center(child: CircularProgressIndicator())));
            case AuthStatus.loggedOut:
              return const AuthPage();
            case AuthStatus.loggedIn:
              return const Shell();
          }
        },
      );
}
