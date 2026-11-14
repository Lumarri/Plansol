import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'store.dart';
import 'theme.dart';

void main() => runApp(PlansolApp());

class PlansolApp extends StatelessWidget {
  PlansolApp({super.key, PlansolStore? store})
    : store = store ?? PlansolStore();
  final PlansolStore store;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Plansol · Buenas manos, buenos acuerdos',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Palette.paper,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: child!,
    ),
    home: PlansolShell(store: store),
  );
}
