import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/ui/kit.dart';

void main() {
  for (final b in Brightness.values) {
    testWidgets('selected filter chips are painted in the AppBar blue ($b)', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(b),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  ChoiceChip(label: Text('Aktif'), selected: true),
                  SizedBox(width: 12),
                  ChoiceChip(label: Text('Lainnya'), selected: false),
                ]),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final pixel = await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        // sample the left padding area of the active chip (inside the pill, left of the text)
        final chipBox = tester.getRect(find.widgetWithText(ChoiceChip, 'Aktif'));
        final origin = tester.getTopLeft(find.byKey(key));
        int at(double x, double y) {
          final i = ((y.round()) * img.width + x.round()) * 4;
          return (data.getUint8(i + 3) << 24) | (data.getUint8(i) << 16) | (data.getUint8(i + 1) << 8) | data.getUint8(i + 2);
        }

        return at(chipBox.left - origin.dx + 8, chipBox.center.dy - origin.dy);
      });
      expect(pixel, brand.toARGB32());
    });
  }
}
