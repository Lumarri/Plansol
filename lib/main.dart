import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app.dart';
import 'store.dart';
import 'theme.dart';
import 'platform/platform_shell.dart';
import 'platform/api.dart';
import 'platform/job_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PlansolApp());
}

class PlansolApp extends StatefulWidget {
  const PlansolApp({super.key, this.store, this.employmentModel});
  final PlansolStore? store;
  final EmploymentModel? employmentModel;

  @override
  State<PlansolApp> createState() => _PlansolAppState();
}

class _PlansolAppState extends State<PlansolApp> {
  late final EmploymentModel? employmentModel = widget.store == null
      ? widget.employmentModel ?? EmploymentModel()
      : null;
  final navigator = GlobalKey<NavigatorState>();
  String previousUser = '';

  @override
  void initState() {
    super.initState();
    employmentModel?.addListener(sessionChanged);
  }

  void sessionChanged() {
    final next = employmentModel!.userId;
    if (previousUser.isNotEmpty && next.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) navigator.currentState?.popUntil((route) => route.isFirst);
      });
    }
    previousUser = next;
  }

  @override
  void dispose() {
    employmentModel?.removeListener(sessionChanged);
    if (widget.employmentModel == null) employmentModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    title: 'Plansol',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('es', 'PE'),
    supportedLocales: const [Locale('es', 'PE')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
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
    home: widget.store != null
        ? PlansolShell(store: widget.store!)
        : EmploymentShell(model: employmentModel),
    onGenerateRoute: (settings) {
      final path = Uri.tryParse(settings.name ?? '')?.path ?? '';
      final parts = path.split('/').where((s) => s.isNotEmpty).toList();
      if (parts.length == 2 && parts.first == 'jobs') {
        return MaterialPageRoute(
          builder: (_) => VacancyPage(model: employmentModel!, id: parts.last),
        );
      }
      return null;
    },
  );
}
