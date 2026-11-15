import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plansol/main.dart';
import 'package:plansol/platform/api.dart';
import 'package:plansol/platform/job_page.dart';
import 'package:plansol/platform/employer_pages.dart';
import 'package:plansol/platform/search_page.dart';
import 'package:plansol/theme.dart';

Json vacancy({String title = 'Atención al cliente en turno tarde'}) => {
  'id': 'job-one',
  'org_id': 'company-one',
  'company': 'Café de Barrio',
  'title': title,
  'description':
      'Atender pedidos y organizar el espacio junto al equipo del local.',
  'district': 'San Juan de Lurigancho',
  'mode': 'onsite',
  'type': 'part_time',
  'level': 'none',
  'schedule': 'Lunes a viernes de cuatro a ocho de la tarde',
  'address': 'Dirección de prueba 123',
  'salary_min': 700,
  'salary_max': 900,
  'period': 'month',
  'currency': 'PEN',
  'revision': 1,
  'state': 'published',
  'accepting': true,
  'method': 'internal',
  'requires_cv': false,
  'questions': <Json>[],
  'created': '2026-11-14T15:00:00+00:00',
  'deadline': '',
};

http.Response response(Json body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

EmploymentModel model(
  FutureOr<http.Response> Function(http.Request) handler, {
  bool signedIn = true,
}) {
  final m = EmploymentModel(
    api: PlansolApi(client: MockClient((request) async => handler(request))),
    persist: false,
  );
  if (signedIn) {
    m.user = {
      'id': 'candidate',
      'name': 'Valeria Torres',
      'phone': '',
      'email': '',
      'district': 'Los Olivos',
    };
  }
  m.restoring = false;
  return m;
}

Future<void> host(
  WidgetTester tester,
  Widget child, {
  double width = 390,
  double scale = 1,
  double keyboard = 0,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: child));
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String label, String value) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'DM Sans',
    )..addFont(rootBundle.load('assets/fonts/DMSans.ttf'))).load();
  });

  testWidgets(
    'Visitor sees Lima and useful entry filters, with retry after a real failure',
    (tester) async {
      var fail = true;
      final m = model(
        (request) => fail
            ? response({
                'error': 'temporary',
                'message': 'No pudimos cargar los empleos.',
              }, 503)
            : response({
                'items': [vacancy()],
                'cursor': '',
              }),
        signedIn: false,
      );
      addTearDown(m.dispose);
      await host(tester, Scaffold(body: EmploymentSearch(model: m)));
      expect(find.text('Encuentra trabajo en Lima'), findsOneWidget);
      expect(find.text('Sin experiencia'), findsOneWidget);
      await tester.ensureVisible(find.text('Reintentar'));
      fail = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Atención al cliente en turno tarde'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Old search responses cannot replace the latest query', (
    tester,
  ) async {
    final first = Completer<http.Response>();
    final second = Completer<http.Response>();
    final m = model((request) {
      final q = request.url.queryParameters['q'];
      if (q == 'antigua') return first.future;
      if (q == 'nueva') return second.future;
      return response({'items': [], 'cursor': ''});
    });
    addTearDown(m.dispose);
    await host(tester, Scaffold(body: EmploymentSearch(model: m)));
    await tester.enterText(
      find.byKey(const Key('employment-query')),
      'antigua',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byKey(const Key('employment-query')), 'nueva');
    await tester.pump(const Duration(milliseconds: 350));
    second.complete(
      response({
        'items': [vacancy(title: 'Resultado nuevo')],
        'cursor': '',
      }),
    );
    await tester.pumpAndSettle();
    first.complete(
      response({
        'items': [vacancy(title: 'Resultado viejo')],
        'cursor': '',
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Resultado nuevo'), findsOneWidget);
    expect(find.text('Resultado viejo'), findsNothing);
  });

  testWidgets('An empty community differs from a search with no matches', (
    tester,
  ) async {
    var empty = true;
    final m = model(
      (request) =>
          response({'items': [], 'cursor': '', 'catalog_empty': empty}),
      signedIn: false,
    );
    addTearDown(m.dispose);
    await host(tester, Scaffold(body: EmploymentSearch(model: m)));
    expect(find.text('Todavía no hay empleos publicados'), findsOneWidget);
    expect(find.text('Publicar un trabajo'), findsOneWidget);
    expect(find.text('Ningún empleo coincide'), findsNothing);
    empty = false;
    await tester.enterText(
      find.byKey(const Key('employment-query')),
      'administración',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Ningún empleo coincide'), findsOneWidget);
    expect(find.text('Publicar un trabajo'), findsNothing);
  });

  testWidgets(
    'Returning from an offer preserves loaded pages and reading position',
    (tester) async {
      var searches = 0;
      final m = model((request) {
        if (request.url.path.endsWith('/jobs')) {
          searches++;
          return response({
            'items': List.generate(
              12,
              (index) => {
                ...vacancy(title: 'Oportunidad número $index'),
                'id': 'job-$index',
              },
            ),
            'cursor': 'next-page',
          });
        }
        final id = request.url.pathSegments.last;
        return response({
          ...vacancy(title: 'Oportunidad número ${id.split('-').last}'),
          'id': id,
        });
      }, signedIn: false);
      addTearDown(m.dispose);
      await host(tester, Scaffold(body: EmploymentSearch(model: m)));
      final list = tester.widget<ListView>(
        find.descendant(
          of: find.byType(EmploymentSearch),
          matching: find.byType(ListView),
        ),
      );
      final target = find.text('Oportunidad número 4');
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      final offset = list.controller!.offset;
      expect(offset, greaterThan(300));
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byType(VacancyPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(list.controller!.offset, closeTo(offset, 1));
      expect(searches, 1);
      expect(find.text('Oportunidad número 11'), findsOneWidget);
      expect(find.text('Ver más empleos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Application validates phone, reviews data and waits for confirmation',
    (tester) async {
      final sent = Completer<http.Response>();
      var sends = 0;
      Json? body;
      final m = model((request) {
        if (request.url.path.endsWith('/apply')) {
          sends++;
          body = object(jsonDecode(request.body));
          return sent.future;
        }
        if (request.url.path.contains('/applications/')) {
          return response({
            'id': 'application-one',
            'own': true,
            'state': 'submitted',
            'created': '2026-11-14T15:00:00Z',
            'data': {
              'job': vacancy(),
              'company': 'Café de Barrio',
              'profile': {'name': 'Valeria'},
              'message': 'Disponible para trabajar por las tardes.',
              'phone': '987654321',
              'email': '',
            },
            'preference': {'archived': 0},
            'events': [],
            'interviews': [],
          });
        }
        return response({});
      });
      addTearDown(m.dispose);
      await host(tester, InternalApplicationPage(model: m, job: vacancy()));
      await fill(
        tester,
        'Cómo puedes ayudar',
        'Disponible para trabajar por las tardes.',
      );
      await tester.tap(find.text('Revisar postulación'));
      await tester.pumpAndSettle();
      expect(sends, 0);
      await fill(tester, 'Celular (obligatorio)', '987654321');
      await tester.tap(find.text('Revisar postulación'));
      await tester.pumpAndSettle();
      expect(find.text('Revisa antes de enviar'), findsOneWidget);
      await tester.tap(find.text('Enviar postulación'));
      await tester.pump();
      expect(find.text('Postulación enviada'), findsNothing);
      expect(find.text('Enviando…'), findsOneWidget);
      expect(sends, 1);
      expect(body!['email'], '');
      expect(body!['phone'], '987654321');
      sent.complete(response({'id': 'application-one'}));
      await tester.pumpAndSettle();
      expect(find.text('Postulación enviada'), findsOneWidget);
      expect(m.drafts, isEmpty);
    },
  );

  testWidgets(
    'Back keeps an application draft, and server rejection keeps answers',
    (tester) async {
      final m = model(
        (request) => response({
          'error': 'closed',
          'message': 'La vacante cerró. Tu borrador se conserva.',
        }, 409),
      );
      addTearDown(m.dispose);
      await host(
        tester,
        InternalApplicationPage(
          model: m,
          job: vacancy(),
          draft: {
            'message': 'Puedo atender a los clientes por las tardes.',
            'phone': '987654321',
          },
        ),
      );
      await tester.tap(find.text('Revisar postulación'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar postulación'));
      await tester.pumpAndSettle();
      expect(
        find.text('La vacante cerró. Tu borrador se conserva.'),
        findsOneWidget,
      );
      expect(
        find.text('Puedo atender a los clientes por las tardes.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      expect(m.drafts['job-one']!['phone'], '987654321');
      await tester.pump(const Duration(milliseconds: 300));
    },
  );

  for (final width in [320.0, 390.0]) {
    testWidgets(
      'Narrow application supports long content, text 200 percent and keyboard at $width',
      (tester) async {
        final m = model((_) => response({}));
        addTearDown(m.dispose);
        await host(
          tester,
          InternalApplicationPage(
            model: m,
            job: vacancy(
              title: 'Apoyo en atención al cliente y organización de pedidos durante el turno de la tarde',
            ),
          ),
          width: width,
          scale: 2,
          keyboard: 280,
        );
        expect(tester.takeException(), isNull);
        final footer = tester.getRect(
          find.widgetWithText(FilledButton, 'Revisar postulación'),
        );
        expect(footer.bottom, lessThanOrEqualTo(844 - 280));
        expect(footer.height, greaterThanOrEqualTo(48));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  }

  testWidgets('Publication preserves details between separate steps', (
    tester,
  ) async {
    final m = model((_) => response({}));
    m.organization = 'company-one';
    addTearDown(m.dispose);
    await host(tester, VacancyEditor(model: m));
    await fill(
      tester,
      'Título del puesto o tarea',
      'Apoyo en cafetería durante las tardes',
    );
    await fill(
      tester,
      'Funciones y resultado esperado',
      'Atender pedidos y organizar el local con apoyo del equipo.',
    );
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 2 de 5 · Lugar y horario'), findsOneWidget);
    await tester.tap(find.text('Volver al paso anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Apoyo en cafetería durante las tardes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Default app uses the connected platform with accessible navigation at 200 percent',
    (tester) async {
      final m = model(
        (_) => response({'items': [], 'cursor': ''}),
        signedIn: false,
      );
      addTearDown(m.dispose);
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(PlansolApp(employmentModel: m));
      await tester.pumpAndSettle();
      expect(find.text('Encuentra trabajo en Lima'), findsOneWidget);
      expect(
        tester.getRect(find.text('Mis empleos')).bottom,
        lessThanOrEqualTo(844),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
