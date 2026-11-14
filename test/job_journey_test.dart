import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plansol/career/worker_profile.dart';
import 'package:plansol/jobs/job_details_page.dart';
import 'package:plansol/location/lima_locations.dart';
import 'package:plansol/main.dart';
import 'package:plansol/models.dart';
import 'package:plansol/search/job_search.dart';
import 'package:plansol/store.dart';
import 'package:plansol/theme.dart';
import 'package:plansol/widgets.dart';

const longJob = Job(
  id: 'long-fixture',
  title: 'Instalar repisas de madera y reparar muebles para una sala con poco espacio',
  description: 'Instalar tres repisas, revisar los soportes y reparar las puertas de un armario. Necesitamos coordinar las medidas antes de comenzar.',
  category: Category.repairs,
  amount: 100000,
  location: 'San Juan de Lurigancho',
  owner: 'María Fernanda y José Luis de la comunidad',
  initials: 'MJ',
  color: Colors.grey,
  when: 'El próximo sábado por la tarde, previa coordinación',
);

class RetryStore extends PlansolStore {
  bool fail = true;
  @override
  bool apply(
    Job job,
    int amount,
    String message, {
    required String phone,
    String? email,
  }) {
    if (fail) throw StateError('Injected local failure');
    return super.apply(job, amount, message, phone: phone, email: email);
  }
}

Future<void> load(
  WidgetTester tester,
  PlansolStore store, {
  double width = 390,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(PlansolApp(store: store));
  await tester.pumpAndSettle();
}

Future<void> openJob(WidgetTester tester, Job job) async {
  await tester.ensureVisible(find.text(job.title).first);
  await tester.tap(find.text(job.title).first);
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('start-application')));
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String key, String value) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> send(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('send-application')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'DM Sans',
    )..addFont(rootBundle.load('assets/fonts/DMSans.ttf'))).load();
  });

  test('Enabled text and semantic colors have at least 4.5 to 1 contrast', () {
    final theme = buildTheme();
    final pairs = [
      (theme.textTheme.bodyMedium!.color!, Palette.paper),
      (Palette.muted, Palette.paper),
      (Palette.muted, Palette.white),
      (Palette.ink, Palette.sage),
      (Palette.white, Palette.ink),
      (theme.colorScheme.error, Palette.white),
      (Palette.success, Palette.successSurface),
    ];
    for (final pair in pairs) {
      final luminances = [
        pair.$1.computeLuminance(),
        pair.$2.computeLuminance(),
      ]..sort();
      expect(
        (luminances.last + .05) / (luminances.first + .05),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('Android back preserves the proposal, search and list position', (
    tester,
  ) async {
    final store = PlansolStore();
    await load(tester, store);
    await tester.enterText(find.byKey(const Key('search-jobs')), 'de');
    await tester.pumpAndSettle();
    final job = store.jobs[2];
    await tester.ensureVisible(find.text(job.title));
    final rootScroll = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView).first)
        .controller!;
    final previousOffset = rootScroll.offset;
    expect(previousOffset, greaterThan(0));
    await openJob(tester, job);
    await start(tester);
    await fill(tester, 'application-amount', '175');
    await fill(
      tester,
      'application-message',
      'Puedo llevar mis herramientas y ayudar con la mudanza.',
    );
    await fill(tester, 'application-phone', '+51 987 654 321');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Continuar propuesta'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver a trabajos'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('search-jobs')))
          .controller!
          .text,
      'de',
    );
    expect(rootScroll.offset, closeTo(previousOffset, 1));
    expect(store.applicationDraftFor(job)!.amount, '175');
    await openJob(tester, job);
    await start(tester);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('application-message')))
          .controller!
          .text,
      'Puedo llevar mis herramientas y ayudar con la mudanza.',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('application-phone')))
          .controller!
          .text,
      '+51 987 654 321',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Validate, send once and continue directly to My activity', (
    tester,
  ) async {
    final store = PlansolStore();
    await load(tester, store);
    await openJob(tester, store.jobs.first);
    await start(tester);
    await fill(
      tester,
      'application-message',
      'Instalo repisas con mis propias herramientas.',
    );
    await send(tester);
    expect(store.applications, isEmpty);
    expect(
      find.text('Deja un teléfono para que puedan contactarte.'),
      findsOneWidget,
    );
    await fill(tester, 'application-phone', '987654321');
    await tester.tap(find.byKey(const Key('send-application')));
    await tester.tap(
      find.byKey(const Key('send-application')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(store.applications, hasLength(1));
    expect(store.applicationDraftFor(store.jobs.first), isNull);
    expect(find.byType(ApplicationPage), findsNothing);
    await tester.tap(find.byKey(const Key('view-application')));
    await tester.pumpAndSettle();
    expect(find.text('Teléfono: +51987654321'), findsOneWidget);
    expect(find.text('Ver seguimiento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A failed save keeps the inputs and allows a real retry', (
    tester,
  ) async {
    final store = RetryStore();
    await load(tester, store);
    await openJob(tester, store.jobs.first);
    await start(tester);
    await fill(
      tester,
      'application-message',
      'Puedo instalar las repisas y llevar herramientas.',
    );
    await fill(tester, 'application-phone', '987654321');
    await send(tester);
    expect(find.textContaining('Lo que escribiste sigue aquí'), findsOneWidget);
    expect(store.applications, isEmpty);
    expect(store.applicationDraftFor(store.jobs.first)!.phone, '987654321');
    store.fail = false;
    await send(tester);
    expect(store.applications, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('The empty community is distinct from a query with no matches', (
    tester,
  ) async {
    final empty = PlansolStore()
      ..agreements.clear()
      ..jobs.clear();
    await load(tester, empty);
    expect(find.text('Todavía no hay trabajos'), findsOneWidget);
    expect(find.text('Sin coincidencias'), findsNothing);
    final store = PlansolStore();
    await load(tester, store);
    await tester.enterText(
      find.byKey(const Key('search-jobs')),
      'astronauta sin coincidencias',
    );
    await tester.pumpAndSettle();
    expect(find.text('Sin coincidencias'), findsOneWidget);
    await tester.ensureVisible(find.text('Limpiar búsqueda y filtros'));
    await tester.tap(find.text('Limpiar búsqueda y filtros'));
    await tester.pumpAndSettle();
    expect(find.byType(JobCard), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Removing a filter preserves all the other criteria', (
    tester,
  ) async {
    final store = PlansolStore();
    store.saveSearch(
      const JobSearch(
        zone: LimaZone.center,
        district: 'Barranco',
        category: Category.moving,
        minAmount: 100,
        maxAmount: 200,
        urgentOnly: true,
      ),
    );
    await load(tester, store);
    await tester.tap(find.text('Guardados'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(Key('restore-${store.savedSearches.single.id}')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('active-filter-urgent')));
    await tester.tap(find.byKey(const Key('active-filter-urgent')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active-filter-urgent')), findsNothing);
    expect(find.byKey(const Key('active-filter-district')), findsOneWidget);
    expect(find.byKey(const Key('active-filter-budget')), findsOneWidget);
    await tester.tap(find.byKey(const Key('active-filter-category')));
    await tester.pumpAndSettle();
    expect(find.byType(JobCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.6, 2.0]) {
      testWidgets(
        'Long content, keyboard and text scale $scale fit at $width px',
        (tester) async {
          final store = PlansolStore();
          store.jobs.insert(0, longJob);
          store.updateProfile(
            WorkerProfile(
              name: 'María Fernanda de la comunidad de San Juan',
              phone: '987654321',
            ),
          );
          await load(tester, store, width: width, scale: scale);
          expect(tester.takeException(), isNull);
          final navigation = find.byType(NavigationBar);
          final label = find.descendant(
            of: navigation,
            matching: find.text('Mi actividad'),
          );
          expect(tester.getBottomRight(label).dy, lessThanOrEqualTo(844));
          expect(
            tester.getTopLeft(label).dy,
            greaterThanOrEqualTo(tester.getTopLeft(navigation).dy),
          );
          await openJob(tester, longJob);
          expect(tester.takeException(), isNull);
          expect(find.text('S/ 100000'), findsOneWidget);
          await start(tester);
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          await fill(
            tester,
            'application-message',
            'Tengo experiencia y herramientas para instalar las repisas.',
          );
          await fill(tester, 'application-email', 'correo-invalido');
          final sendButton = find.byKey(const Key('send-application'));
          expect(
            tester.getBottomRight(sendButton).dy,
            lessThanOrEqualTo(844 - 280),
          );
          await send(tester);
          expect(
            find.text('Escribe un correo válido o deja este campo vacío.'),
            findsOneWidget,
          );
          expect(store.applications, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Saving and discarding a draft have separate, reversible decisions',
    (tester) async {
      final store = PlansolStore();
      await load(tester, store);
      await openJob(tester, store.jobs.first);
      await start(tester);
      await fill(
        tester,
        'application-message',
        'Puedo instalar tus repisas con mis herramientas.',
      );
      await tester.tap(find.byKey(const Key('save-application-draft')));
      await tester.pumpAndSettle();
      expect(find.text('Continuar propuesta'), findsOneWidget);
      await start(tester);
      Future<void> discard() async {
        await tester.tap(find.byTooltip('Opciones del borrador'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Descartar borrador'));
        await tester.pumpAndSettle();
      }

      await discard();
      await tester.tap(find.text('Conservar'));
      await tester.pumpAndSettle();
      expect(store.applicationDraftFor(store.jobs.first), isNotNull);
      await discard();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(store.applicationDraftFor(store.jobs.first), isNull);
      expect(store.applications, isEmpty);
      expect(find.text('Postular a este trabajo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'The journey has labeled Android touch targets and readable contrast',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final store = PlansolStore();
        await load(tester, store);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await openJob(tester, store.jobs.first);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await start(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
