import 'dart:math' as math;
import 'package:find_my_cuak/app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

double _channelLuminance(double c) {
  return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final r = _channelLuminance(color.r);
  final g = _channelLuminance(color.g);
  final b = _channelLuminance(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Dark Mode SnackBar uses AA-compliant text contrast for default, safe, and sos snackbars', (tester) async {
    Future<void> checkSnackBar({
      required String label,
      Color? backgroundColor,
      TextStyle? textStyle,
      required Color expectedBackground,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: backgroundColor,
                      content: Text(label, style: textStyle),
                    ),
                  );
                },
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final textWidget = tester.widget<Text>(find.text(label));
      final textElement = tester.element(find.text(label));
      final resolvedColor =
          textWidget.style?.color ?? DefaultTextStyle.of(textElement).style.color!;
      final ratio = _contrastRatio(resolvedColor, expectedBackground);
      expect(
        ratio,
        greaterThanOrEqualTo(4.5),
        reason: 'WCAG AA failed for "$label": contrast=$ratio',
      );
    }

    await checkSnackBar(
      label: 'Default Dark SnackBar',
      expectedBackground: CuakColors.darkSurface,
    );
    await checkSnackBar(
      label: 'Safe Dark SnackBar',
      backgroundColor: CuakColors.safe,
      textStyle: const TextStyle(color: CuakColors.safeOnColor),
      expectedBackground: CuakColors.safe,
    );
    await checkSnackBar(
      label: 'SOS Dark SnackBar',
      backgroundColor: CuakColors.sos,
      textStyle: const TextStyle(color: Colors.white),
      expectedBackground: CuakColors.sos,
    );
  });
}
