import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/lulama_logo.dart';
import 'package:lulama/features/onboarding/splash_onboarding.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the Echo Mark, the glass face and the written name (and a few
/// frames of the writing) to build/audit/logo.png, to look at by eye.
void main() {
  testWidgets('logo sheet', (tester) async {
    final c = AuraColors.palette(AuraPalette.videoViolet);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(900, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget script(double l, double s, double sh) => CustomPaint(
        size: const Size(400, 171), painter: LulamaScriptPainter(color: c.text, swashColor: c.warm, letters: l, swash: s, sheen: sh));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: Container(
          color: c.background,
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CustomPaint(size: const Size.square(200), painter: GlassFacePainter(tint: AuraColors.royalViolet, ink: c.text)),
              const SizedBox(width: 20),
              CustomPaint(size: const Size.square(200), painter: EchoMarkPainter(color: c.text, accent: c.accent)),
              const SizedBox(width: 20),
              CustomPaint(size: const Size.square(48), painter: EchoMarkPainter(color: c.text, accent: c.accent)),
            ]),
            script(1, 1, 0),
            Row(children: [
              SizedBox(width: 280, height: 120, child: FittedBox(child: script(0.35, 0, 0))),
              SizedBox(width: 280, height: 120, child: FittedBox(child: script(0.75, 0, 0))),
              SizedBox(width: 280, height: 120, child: FittedBox(child: script(1, 1, 0.5))),
            ]),
            Row(children: [
              CustomPaint(size: const Size.square(36), painter: EchoMarkPainter(color: c.text, accent: c.accent)),
              const SizedBox(width: 6),
              LulamaScript(height: 34, color: c.text, showSwash: false),
            ]),
          ]),
        ),
      ),
    ));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await boundary.toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/audit/logo.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });

  testWidgets('intro frames', (tester) async {
    final c = AuraColors.palette(AuraPalette.videoViolet);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1600, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const ts = [0.08, 0.17, 0.30, 0.37, 0.55, 0.75, 0.9, 1.0];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Wrap(children: [
          for (final t in ts) SizedBox(width: 400, height: 380, child: ClipRect(child: Stack(children: [
            Positioned.fill(child: IntroFrame(t: t, colors: c)),
            Positioned(left: 8, top: 8, child: Text('t=$t', style: const TextStyle(color: Colors.white, fontSize: 12))),
          ]))),
        ]),
      ),
    ));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await boundary.toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/audit/intro.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
