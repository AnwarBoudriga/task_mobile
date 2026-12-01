import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../data/task_store.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// Log in / sign up. Shown whenever there is no valid session.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool signup = false, busy = false, hidePassword = true;
  String? error;

  @override
  void initState() {
    super.initState();
    error = store.error; // e.g. "session expired"
    store.error = null;
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  String? _validate() {
    if (signup && name.text.trim().length < 2) return tr('auth.enterName');
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email.text.trim())) return tr('auth.badEmail');
    if (password.text.length < 8 && signup) return tr('auth.shortPassword');
    if (password.text.isEmpty) return tr('auth.shortPassword');
    return null;
  }

  Future<void> submit() async {
    if (busy) return;
    final problem = _validate();
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final result = signup
        ? await store.register(name.text.trim(), email.text.trim(), password.text)
        : await store.login(email.text.trim(), password.text);
    if (!mounted) return; // success: AuthGate already switched to the app
    setState(() {
      busy = false;
      error = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: kGrey),
          prefixIcon: Icon(icon, size: 18, color: kGrey),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        );
    return Scaffold(
      body: Bg(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  filterChip('العربية', appLang.value == 'ar', () => setLang('ar')),
                  const SizedBox(width: 8),
                  filterChip('English', appLang.value == 'en', () => setLang('en')),
                ]),
                const SizedBox(height: 28),
                const Icon(Icons.task_alt, size: 48, color: kPurple),
                const SizedBox(height: 12),
                Center(child: txt(tr('app.name'), s: 26, w: FontWeight.w800)),
                const SizedBox(height: 4),
                Center(child: txt(signup ? tr('auth.create') : tr('auth.welcome'), s: 13, c: kGrey)),
                const SizedBox(height: 24),
                if (signup) ...[
                  TextField(controller: name, textInputAction: TextInputAction.next, decoration: deco(tr('auth.name'), Icons.person_outline)),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr, // emails are always left-to-right
                  decoration: deco(tr('auth.email'), Icons.mail_outline),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: hidePassword,
                  textDirection: TextDirection.ltr,
                  onSubmitted: (_) => submit(),
                  decoration: deco(tr('auth.password'), Icons.lock_outline,
                      suffix: IconButton(icon: Icon(hidePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18), onPressed: () => setState(() => hidePassword = !hidePassword))),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFFBE4E4), borderRadius: BorderRadius.circular(10)),
                    child: Text(error!, style: const TextStyle(fontSize: 11, color: Color(0xFFE5484D))),
                  ),
                ],
                const SizedBox(height: 20),
                bigBtn(busy ? tr('saving') : (signup ? tr('auth.signup') : tr('auth.login')), busy ? () {} : submit),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    signup = !signup;
                    error = null;
                  }),
                  child: txt(signup ? tr('auth.toLogin') : tr('auth.toSignup'), s: 12, c: kPurple),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
