import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plansol/location/lima_locations.dart';
import 'package:plansol/main.dart';
import 'package:plansol/models.dart';
import 'package:plansol/store.dart';
import 'package:plansol/theme.dart';
import 'package:plansol/widgets.dart';

const northJob = Job(
  id: 'north-fixture',
  title: 'Una mano para pintar mi sala en Comas',
  description:
      'Pintar una sala pequeña y proteger los muebles durante el trabajo.',
  category: Category.home,
  amount: 160,
  location: 'Comas',
  address: 'Pasaje de prueba 123',
  owner: 'Perfil de prueba',
  initials: 'PP',
  color: Palette.sage,
);

Future<void> load(
  WidgetTester tester,
  PlansolStore store, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(PlansolApp(store: store));
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, String key, String label) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  final option = find.descendant(
    of: find.byWidgetPredicate((widget) => widget is DropdownMenuItem),
    matching: find.text(label),
  );
  await tester.scrollUntilVisible(
    option,
    80,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(option.last);
  await tester.pumpAndSettle();
}

Future<void> next(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('publish-next')));
  await tester.pumpAndSettle();
}

Future<void> openPlace(WidgetTester tester, PlansolStore store) async {
  await load(tester, store);
  await tester.tap(find.byTooltip('Publicar un trabajo'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('publish-category-home')));
  await next(tester);
  await tester.enterText(
    find.byKey(const Key('job-title')),
    'Pintar mi sala en el distrito de Comas',
  );
  await tester.enterText(
    find.byKey(const Key('job-description')),
    northJob.description,
  );
  await next(tester);
}

Future<void> openApplication(
  WidgetTester tester,
  PlansolStore store, {
  Size size = const Size(390, 844),
}) async {
  await load(tester, store, size: size);
  await tester.ensureVisible(find.byType(JobCard).first);
  await tester.tap(find.text(store.jobs.first.title));
  await tester.pumpAndSettle();
  final start = find.byKey(const Key('start-application'));
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pumpAndSettle();
  await fill(
    tester,
    'application-message',
    'Tengo experiencia y herramientas para realizar este trabajo.',
  );
}

Future<void> fill(WidgetTester tester, String key, String value) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> send(WidgetTester tester) async {
  final submit = find.byKey(const Key('send-application'));
  await tester.ensureVisible(submit);
  await tester.tap(submit);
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

  test('Lima catalog covers 43 unique districts and resolves common names', () {
    expect(LimaLocations.districts, hasLength(43));
    expect(LimaLocations.districts.map((d) => d.name).toSet(), hasLength(43));
    expect(LimaLocations.inZone(LimaZone.center), hasLength(16));
    expect(LimaLocations.inZone(LimaZone.north), hasLength(8));
    expect(LimaLocations.inZone(LimaZone.east), hasLength(8));
    expect(LimaLocations.inZone(LimaZone.south), hasLength(11));
    expect(LimaLocations.find('Surco')?.name, 'Santiago de Surco');
    expect(LimaLocations.find('Lima')?.name, 'Cercado de Lima');
    expect(
      LimaLocations.find('San Martin de Porres, Lima')?.zone,
      LimaZone.north,
    );
    expect(LimaLocations.find('Lurigancho-Chosica')?.zone, LimaZone.east);
    expect(LimaLocations.find('Callao'), isNull);
  });

  testWidgets(
    'Publisher must enter the address and select a district after changing zone',
    (tester) async {
      final store = PlansolStore();
      await openPlace(tester, store);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('job-address')))
            .controller!
            .text,
        isEmpty,
      );
      await next(tester);
      expect(find.byKey(const Key('job-address')), findsOneWidget);
      await fill(tester, 'job-address', 'Pasaje de prueba 123');
      await choose(tester, 'job-zone', 'Lima Norte');
      expect(find.text('Barranco'), findsNothing);
      await next(tester);
      expect(find.text('Elige un distrito de esta zona.'), findsOneWidget);
      await choose(tester, 'job-location', 'Comas');
      await next(tester);
      await fill(tester, 'job-amount', '160');
      await next(tester);
      expect(store.jobs, hasLength(6));
      expect(find.text('Lima Norte · Comas'), findsOneWidget);
      expect(find.text('Pasaje de prueba 123'), findsOneWidget);
      await tester.tap(find.byKey(const Key('publish-submit')));
      await tester.pumpAndSettle();
      expect(store.jobs.first.location, 'Comas');
      expect(store.jobs.first.zone, LimaZone.north);
      expect(store.jobs.first.address, 'Pasaje de prueba 123');
      await tester.tap(find.text(store.jobs.first.title));
      await tester.pumpAndSettle();
      expect(find.text('Pasaje de prueba 123'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Community location uses the same zones and districts and commits on save',
    (tester) async {
      final store = PlansolStore()..publish(northJob);
      await load(tester, store);
      await tester.tap(find.byKey(const Key('choose-community')));
      await tester.pumpAndSettle();
      await choose(tester, 'community-zone', 'Lima Norte');
      await choose(tester, 'community-location', 'Comas');
      expect(store.location, 'Barranco, Lima');
      await tester.tap(find.byKey(const Key('community-location-submit')));
      await tester.pumpAndSettle();
      expect(store.location, 'Comas, Lima');
      expect(find.byType(JobCard), findsOneWidget);
      expect(find.text(northJob.title), findsOneWidget);
      await tester.tap(find.text('Comas, Lima'));
      await tester.pumpAndSettle();
      await choose(tester, 'community-zone', 'Lima Sur');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(store.location, 'Comas, Lima');
      expect(find.byType(JobCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Zone filters support all districts, district changes, and reset',
    (tester) async {
      final store = PlansolStore()..publish(northJob);
      await load(tester, store);
      await tester.ensureVisible(find.byIcon(Icons.tune_rounded));
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await choose(tester, 'filter-zone', 'Lima Norte');
      await tester.tap(find.byKey(const Key('filter-submit')));
      await tester.pumpAndSettle();
      expect(find.byType(JobCard), findsOneWidget);
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await choose(tester, 'filter-location', 'Carabayllo');
      await tester.tap(find.byKey(const Key('filter-submit')));
      await tester.pumpAndSettle();
      expect(find.byType(JobCard), findsNothing);
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await choose(tester, 'filter-zone', 'Todas las zonas');
      await choose(tester, 'filter-location', 'Miraflores');
      expect(find.text('Lima Centro'), findsOneWidget);
      await tester.tap(find.byKey(const Key('filter-submit')));
      await tester.pumpAndSettle();
      expect(find.byType(JobCard), findsNWidgets(2));
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restablecer'));
      await tester.pumpAndSettle();
      expect(find.byType(JobCard), findsNWidgets(7));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Applications require a valid phone and permit an empty email', (
    tester,
  ) async {
    final store = PlansolStore();
    await openApplication(tester, store);
    await send(tester);
    expect(store.applications, isEmpty);
    await fill(tester, 'application-phone', '12345');
    await send(tester);
    expect(store.applications, isEmpty);
    await fill(tester, 'application-phone', '+51 987 654 321');
    await fill(tester, 'application-email', 'correo-invalido');
    await send(tester);
    expect(store.applications, isEmpty);
    await fill(tester, 'application-email', '');
    await send(tester);
    expect(store.applications, hasLength(1));
    expect(store.applications.first.phone, '+51987654321');
    expect(store.applications.first.email, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mi actividad'));
    await tester.pumpAndSettle();
    expect(find.text('Teléfono: +51987654321'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Optional email is stored when supplied, including on small keyboards',
    (tester) async {
      final store = PlansolStore();
      await openApplication(tester, store, size: const Size(320, 740));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await fill(tester, 'application-phone', '987654321');
      await fill(tester, 'application-email', ' persona+trabajo@example.com ');
      await send(tester);
      expect(store.applications, hasLength(1));
      expect(store.applications.first.email, 'persona+trabajo@example.com');
      expect(tester.takeException(), isNull);
    },
  );

  test('Application state rejects invalid contact details without creating proposals', () {
    final store = PlansolStore();
    for (final phone in ['', '123456789', '+52 987654321', '987654321abc']) {
      expect(
        store.apply(
          store.jobs.first,
          120,
          'Tengo herramientas para realizar este trabajo.',
          phone: phone,
        ),
        isFalse,
      );
    }
    expect(
      store.apply(
        store.jobs.first,
        120,
        'Tengo herramientas para realizar este trabajo.',
        phone: '987654321',
        email: 'persona@dominio..com',
      ),
      isFalse,
    );
    expect(store.applications, isEmpty);
  });
}
