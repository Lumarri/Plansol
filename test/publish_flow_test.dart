import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plansol/main.dart';
import 'package:plansol/publishing/publish_flow.dart';
import 'package:plansol/store.dart';

const title = 'Reparar la puerta de mi cocina';
const description =
    'La puerta necesita ajustar las bisagras y cambiar el picaporte.';

Future<PlansolStore> startFlow(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = PlansolStore();
  await tester.pumpWidget(PlansolApp(store: store));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Publicar un trabajo'));
  await tester.pumpAndSettle();
  return store;
}

Future<void> next(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('publish-next')));
  await tester.pumpAndSettle();
}

Future<void> enterDetails(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('job-title')), title);
  await tester.ensureVisible(find.byKey(const Key('job-description')));
  await tester.enterText(find.byKey(const Key('job-description')), description);
}

Future<void> goToBudget(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('publish-category-repairs')));
  await next(tester);
  await enterDetails(tester);
  await next(tester);
  await tester.tap(find.byKey(const Key('job-location')));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Miraflores'),
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(find.text('Miraflores').last);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('job-address')));
  await tester.enterText(
    find.byKey(const Key('job-address')),
    'Calle de prueba 123, interior 2',
  );
  await tester.ensureVisible(find.byKey(const Key('job-when')));
  await tester.enterText(
    find.byKey(const Key('job-when')),
    'El sábado a las 9',
  );
  await next(tester);
}

Future<void> goToReview(WidgetTester tester) async {
  await goToBudget(tester);
  await tester.enterText(find.byKey(const Key('job-amount')), '160');
  await tester.enterText(
    find.byKey(const Key('job-materials')),
    'Tengo las bisagras y el picaporte.',
  );
  await next(tester);
}

void main() {
  setUpAll(() async {
    final sans = FontLoader('DM Sans')
      ..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    final serif = FontLoader('Lora')
      ..addFont(rootBundle.load('assets/fonts/Lora.ttf'));
    await Future.wait([sans.load(), serif.load()]);
  });

  testWidgets(
    'Each section has its own route and validates before continuing',
    (tester) async {
      final store = await startFlow(tester);
      expect(find.byType(PublishFlow), findsOneWidget);
      expect(find.byKey(const Key('job-title')), findsNothing);
      expect(find.byKey(const Key('job-amount')), findsNothing);
      expect(find.byKey(const Key('publish-submit')), findsNothing);
      await next(tester);
      expect(find.text('Elige una categoría para continuar.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('publish-category-home')));
      await next(tester);
      expect(find.byKey(const Key('job-title')), findsOneWidget);
      expect(find.byKey(const Key('publish-category-home')), findsNothing);
      expect(find.byKey(const Key('job-amount')), findsNothing);
      await next(tester);
      expect(find.byKey(const Key('job-title')), findsOneWidget);
      expect(store.jobs, hasLength(6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Android back moves one screen back and retains draft fields', (
    tester,
  ) async {
    final store = await startFlow(tester);
    await goToBudget(tester);
    await tester.enterText(find.byKey(const Key('job-amount')), '160');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-location')), findsOneWidget);
    expect(find.text('Miraflores'), findsOneWidget);
    expect(find.text('El sábado a las 9'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    expect(find.text(description), findsOneWidget);
    await next(tester);
    await next(tester);
    expect(find.text('160'), findsOneWidget);
    expect(store.jobs, hasLength(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back from the first screen exits without creating a job', (
    tester,
  ) async {
    final store = await startFlow(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PublishFlow), findsNothing);
    expect(find.text('Un buen día para hacer equipo.'), findsOneWidget);
    expect(store.jobs, hasLength(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Review edits return to the summary and publishing happens once',
    (tester) async {
      final store = await startFlow(tester);
      await goToReview(tester);
      expect(store.jobs, hasLength(6));
      final editBudget = find.byKey(const Key('publish-edit-3'));
      await tester.ensureVisible(editBudget);
      await tester.tap(editBudget);
      await tester.pumpAndSettle();
      expect(find.text('Guardar cambios'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('job-amount')), '230');
      await next(tester);
      expect(find.byKey(const Key('publish-submit')), findsOneWidget);
      expect(find.text('S/ 230'), findsOneWidget);
      expect(store.jobs, hasLength(6));
      final submit = find.byKey(const Key('publish-submit'));
      final onPublish = tester.widget<FilledButton>(submit).onPressed!;
      onPublish();
      onPublish();
      await tester.pumpAndSettle();
      expect(store.jobs, hasLength(7));
      final published = store.jobs.first;
      expect(published.title, title);
      expect(published.description, description);
      expect(published.amount, 230);
      expect(published.location, 'Miraflores');
      expect(published.address, 'Calle de prueba 123, interior 2');
      expect(published.when, 'El sábado a las 9');
      expect(published.materials, 'Tengo las bisagras y el picaporte.');
      expect(find.text('Mis publicaciones (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Invalid budget blocks navigation before the review screen', (
    tester,
  ) async {
    final store = await startFlow(tester);
    await goToBudget(tester);
    for (final invalid in ['', '0', '100001']) {
      await tester.enterText(find.byKey(const Key('job-amount')), invalid);
      await next(tester);
      expect(find.byKey(const Key('job-amount')), findsOneWidget);
      expect(find.byKey(const Key('publish-submit')), findsNothing);
    }
    expect(store.jobs, hasLength(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Cancelling an invalid edit cannot bypass publication validation',
    (tester) async {
      final store = await startFlow(tester);
      await goToReview(tester);
      final edit = find.byKey(const Key('publish-edit-1'));
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('job-title')), '');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('job-title')), findsOneWidget);
      expect(store.jobs, hasLength(6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Continue remains above the Android keyboard on small screens', (
    tester,
  ) async {
    await startFlow(tester, size: const Size(320, 740));
    await tester.tap(find.byKey(const Key('publish-category-home')));
    await next(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('publish-next'));
    expect(tester.getBottomRight(button).dy, lessThanOrEqualTo(440));
    await enterDetails(tester);
    await next(tester);
    expect(find.byKey(const Key('job-location')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
