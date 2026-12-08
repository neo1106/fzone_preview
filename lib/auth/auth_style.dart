import 'package:flutter/material.dart';

import '../ui/splash.dart';

/// Look shared by the sign-in and registration pages.

const authNavy = Color(0xFF081431);
const authBlue = Color(0xFF144A9E);

/// Dark training-floor backdrop with the slanted bars of the logo in its blue and yellow.
class GymBackdrop extends CustomPainter {
  const GymBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0E2766), authNavy, Color(0xFF050C1F)], stops: [0, .55, 1]).createShader(rect));

    final w = size.width;
    // Parallelogram leaning like the strokes of the FZ mark.
    void bar(double x, double top, double width, double height, Color color) {
      final lean = height * .55;
      canvas.drawPath(
        Path()
          ..moveTo(x + lean, top)
          ..lineTo(x + lean + width, top)
          ..lineTo(x + width, top + height)
          ..lineTo(x, top + height)
          ..close(),
        Paint()..color = color,
      );
    }

    bar(w * .62, -40, w * .20, size.height * .36, authBlue.withValues(alpha: .45));
    bar(w * .88, -40, w * .07, size.height * .30, BrandWordmark.yellow.withValues(alpha: .85));
    bar(-w * .30, size.height * .70, w * .34, size.height * .34, authBlue.withValues(alpha: .28));
    bar(w * .10, size.height * .80, w * .04, size.height * .24, BrandWordmark.yellow.withValues(alpha: .35));
  }

  @override
  bool shouldRepaint(GymBackdrop oldDelegate) => false;
}

/// Filled, softly outlined field; the border turns blue when focused.
InputDecoration authField(BuildContext context, String label, IconData icon, {Widget? suffix, String? hintText}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));
  final error = Theme.of(context).colorScheme.error;
  return InputDecoration(
    labelText: label,
    hintText: hintText,
    prefixIcon: Icon(icon, size: 21),
    suffixIcon: suffix,
    filled: true,
    fillColor: dark ? const Color(0xFF0F1B36) : const Color(0xFFF4F6FB),
    border: border(Colors.transparent),
    enabledBorder: border(dark ? const Color(0xFF223055) : const Color(0xFFE3E8F3)),
    focusedBorder: border(authBlue, 1.6),
    errorBorder: border(error),
    focusedErrorBorder: border(error, 1.6),
  );
}

BoxDecoration authCard(BuildContext context) => BoxDecoration(
  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF111A2E) : Colors.white,
  borderRadius: BorderRadius.circular(26),
  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 40, offset: const Offset(0, 18))],
);

/// Yellow main button with navy text.
final ButtonStyle authButtonStyle = FilledButton.styleFrom(
  backgroundColor: BrandWordmark.yellow,
  foregroundColor: authNavy,
  disabledBackgroundColor: BrandWordmark.yellow.withValues(alpha: .55),
  minimumSize: const Size(0, 54),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);
