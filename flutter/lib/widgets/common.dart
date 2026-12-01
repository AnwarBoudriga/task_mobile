import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';

Widget card(Widget c, {EdgeInsets p = const EdgeInsets.all(14), Color color = Colors.white}) =>
    Container(padding: p, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)), child: c);

Widget badge(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(8)),
      child: Text(t, style: TextStyle(color: c, fontSize: 10, fontWeight: FontWeight.w600)),
    );

Widget txt(String t, {double s = 13, FontWeight w = FontWeight.w400, Color c = kText}) =>
    Text(t, style: TextStyle(fontSize: s, fontWeight: w, color: c));

Widget bigBtn(String label, VoidCallback f, {Color bg = kPurple, Color fg = Colors.white, IconData? icon}) => SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: f,
        icon: icon == null ? const SizedBox() : Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        style: ElevatedButton.styleFrom(backgroundColor: bg, foregroundColor: fg, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
    );

Widget circleBtn(IconData i, VoidCallback f) => InkWell(
      onTap: f,
      child: Container(width: 38, height: 38, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Icon(i, size: 20, color: kText)),
    );

class Bg extends StatelessWidget {
  final Widget child;
  const Bg({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE6E0FF), Color(0xFFF6F3FF), Color(0xFFDCEBFF)])),
        child: SafeArea(child: child),
      );
}

Widget header(BuildContext c, String title, {Widget? trailing, bool back = true}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(children: [
        back ? circleBtn(Icons.chevron_left, () => Navigator.maybePop(c)) : const SizedBox(width: 38),
        Expanded(child: Center(child: txt(title, s: 18, w: FontWeight.w700))),
        trailing ?? const SizedBox(width: 38),
      ]),
    );

/// Red banner with a "Retry" button, shown when the API is unreachable
Widget errorBanner(String message, VoidCallback onRetry) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFFFBE4E4), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.cloud_off, size: 16, color: Color(0xFFE5484D)),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 11, color: Color(0xFFE5484D)))),
          TextButton(onPressed: onRetry, child: Text(tr('retry'), style: const TextStyle(fontSize: 11))),
        ]),
      ),
    );
