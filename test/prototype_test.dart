import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plansol/main.dart';
import 'package:plansol/models.dart';
import 'package:plansol/store.dart';
import 'package:plansol/widgets.dart';

Future<void> loadApp(
  WidgetTester tester,
  PlansolStore store, {
  Size size = const Size(1440, 1100),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(PlansolApp(store: store));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final sans = FontLoader('DM Sans')
      ..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    final serif = FontLoader('Lora')
      ..addFont(rootBundle.load('assets/fonts/Lora.ttf'));
    await Future.wait([sans.load(), serif.load()]);
  });
  test('A proposal does not accept an agreement for the other person', () {
    final store = PlansolStore();
    final job = store.jobs.first;
    expect(
      store.apply(
        job,
        130,
        'Tengo herramientas y experiencia.',
        phone: '987654321',
      ),
      isTrue,
    );
    expect(
      store.apply(job, 130, 'Una segunda propuesta.', phone: '987654321'),
      isFalse,
    );
    expect(store.applications, hasLength(1));
    store.proposeAgreement(
      job,
      130,
      'Instalar tres repisas con soportes.',
      'Sábado a las 10',
    );
    final agreement = store.agreements.first;
    store.advanceAgreement(agreement);
    expect(agreement.status, AgreementStatus.pending);
    expect(agreement.sentByMe, isTrue);
  });

  for (final size in [
    const Size(390, 844),
    const Size(320, 740),
    const Size(820, 1180),
    const Size(1024, 640),
    const Size(1440, 900),
  ]) {
    testWidgets('Explore renders without overflow at ${size.width} px', (
      tester,
    ) async {
      await loadApp(tester, PlansolStore(), size: size);
      expect(find.text('Un buen día para hacer equipo.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -550),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Android status bar leaves the header buttons fully visible', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await loadApp(tester, PlansolStore(), size: const Size(390, 844));
    final publish = find.byTooltip('Publicar un trabajo');
    expect(tester.getTopLeft(publish).dy, greaterThanOrEqualTo(44));
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish-category-home')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Search is accent insensitive and handles empty results', (
    tester,
  ) async {
    await loadApp(tester, PlansolStore());
    await tester.enterText(find.byKey(const Key('search-jobs')), 'jardineria');
    await tester.pumpAndSettle();
    expect(find.byType(JobCard), findsOneWidget);
    expect(find.text('Darle nueva vida a mi pequeño jardín'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search-jobs')), 'zzzzzzzz');
    await tester.pumpAndSettle();
    expect(find.byType(JobCard), findsNothing);
    expect(find.text('Todavía no hay coincidencias'), findsOneWidget);
  });

  testWidgets('Saved jobs appear in their section and can be removed', (
    tester,
  ) async {
    final store = PlansolStore();
    await loadApp(tester, store);
    final bookmark = find.byTooltip('Guardar trabajo').first;
    await tester.ensureVisible(bookmark);
    await tester.tap(bookmark);
    await tester.pumpAndSettle();
    expect(store.savedIds, hasLength(1));
    await tester.tap(find.text('Guardados'));
    await tester.pumpAndSettle();
    expect(find.byType(JobCard), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar de guardados'));
    await tester.pumpAndSettle();
    expect(find.text('Guarda una próxima oportunidad'), findsOneWidget);
  });

  testWidgets('Publishing validates and adds a job to My publications', (
    tester,
  ) async {
    final store = PlansolStore();
    await loadApp(tester, store, size: const Size(390, 844));
    await tester.tap(find.byTooltip('Publicar un trabajo'));
    await tester.pumpAndSettle();
    final next = find.byKey(const Key('publish-next'));
    await tester.tap(find.byKey(const Key('publish-category-repairs')));
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(store.jobs, hasLength(6));
    final title = find.byKey(const Key('job-title'));
    await tester.ensureVisible(title);
    await tester.enterText(title, 'Reparar la puerta de mi cocina');
    await tester.enterText(
      find.byKey(const Key('job-description')),
      'La puerta necesita ajustar las bisagras y cambiar el picaporte.',
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('job-address')));
    await tester.enterText(
      find.byKey(const Key('job-address')),
      'Calle de prueba 123, interior 2',
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('job-amount')), '160');
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(store.jobs, hasLength(6));
    final submit = find.byKey(const Key('publish-submit'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(store.jobs, hasLength(7));
    expect(store.jobs.first.isMine, isTrue);
    expect(store.jobs.first.category, Category.repairs);
    expect(find.text('Reparar la puerta de mi cocina'), findsOneWidget);
    expect(find.text('Mis publicaciones (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A worker can submit a proposal only once', (tester) async {
    final store = PlansolStore();
    await loadApp(tester, store);
    await tester.ensureVisible(find.byType(JobCard).first);
    await tester.tap(find.text('Unas repisas para mi rincón favorito'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('start-application')));
    await tester.tap(find.byKey(const Key('start-application')));
    await tester.pumpAndSettle();
    final message = find.byKey(const Key('application-message'));
    await tester.ensureVisible(message);
    await tester.enterText(
      message,
      'Tengo herramientas y puedo instalar tus repisas mañana.',
    );
    await tester.ensureVisible(find.byKey(const Key('application-phone')));
    await tester.enterText(
      find.byKey(const Key('application-phone')),
      '987654321',
    );
    await tester.ensureVisible(find.byKey(const Key('send-application')));
    await tester.tap(find.byKey(const Key('send-application')));
    await tester.pumpAndSettle();
    expect(store.applications, hasLength(1));
    expect(
      find.text('Ya enviaste tu propuesta. Puedes verla en Mi actividad.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('start-application')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'An agreement can be accepted and completion requires confirmation',
    (tester) async {
      final store = PlansolStore();
      await loadApp(tester, store);
      await tester.tap(find.text('Mis acuerdos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revisar acuerdo'));
      await tester.pumpAndSettle();
      final advance = find.byKey(const Key('advance-agreement'));
      await tester.ensureVisible(advance);
      await tester.tap(advance);
      await tester.pumpAndSettle();
      expect(store.agreements.first.status, AgreementStatus.active);
      await tester.ensureVisible(advance);
      await tester.tap(advance);
      await tester.pumpAndSettle();
      expect(store.agreements.first.status, AgreementStatus.active);
      await tester.tap(find.text('Sí, completado'));
      await tester.pumpAndSettle();
      expect(store.agreements.first.status, AgreementStatus.done);
      expect(tester.takeException(), isNull);
    },
  );
}
