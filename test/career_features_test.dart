import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plansol/career/profile_page.dart';
import 'package:plansol/career/worker_profile.dart';
import 'package:plansol/location/lima_locations.dart';
import 'package:plansol/main.dart';
import 'package:plansol/models.dart';
import 'package:plansol/search/job_search.dart';
import 'package:plansol/store.dart';
import 'package:plansol/widgets.dart';

Future<void> load(
  WidgetTester tester,
  PlansolStore store, {
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(PlansolApp(store: store));
  await tester.pumpAndSettle();
}

Future<void> reach(WidgetTester tester, Finder finder) async {
  final lists = find.byType(ListView);
  final scrollable = lists.evaluate().isNotEmpty
      ? find.descendant(of: lists.last, matching: find.byType(Scrollable)).first
      : find.byType(Scrollable).last;
  await tester.scrollUntilVisible(finder, 180, scrollable: scrollable);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String key, String value) async {
  final field = find.byKey(Key(key));
  await reach(tester, field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

bool apply(PlansolStore store, Job job) => store.apply(
  job,
  job.amount,
  'Tengo experiencia y herramientas para realizar este trabajo.',
  phone: '987654321',
);

void main() {
  setUpAll(() async {
    await (FontLoader(
      'DM Sans',
    )..addFont(rootBundle.load('assets/fonts/DMSans.ttf'))).load();
    await (FontLoader(
      'Lora',
    )..addFont(rootBundle.load('assets/fonts/Lora.ttf'))).load();
  });

  test('Saved search keeps every criterion, prevents duplicates and refreshes results', () {
    final store = PlansolStore();
    const criteria = JobSearch(
      query: 'mudanza',
      zone: LimaZone.center,
      district: 'Barranco',
      category: Category.moving,
      minAmount: 100,
      maxAmount: 200,
      urgentOnly: true,
      excludeApplied: true,
      forYou: true,
      sort: 'high',
    );
    expect(store.saveSearch(criteria), isTrue);
    expect(store.saveSearch(criteria), isFalse);
    final saved = store.savedSearches.single;
    expect(saved.criteria.signature, criteria.signature);
    expect(
      saved.criteria
          .results(store.jobs, store.profile, store.hasApplied)
          .single
          .id,
      'moving',
    );
    expect(
      apply(store, store.jobs.firstWhere((job) => job.id == 'moving')),
      isTrue,
    );
    expect(
      saved.criteria.results(store.jobs, store.profile, store.hasApplied),
      isEmpty,
    );
    expect(store.withdrawApplication(store.applications.single), isTrue);
    expect(
      saved.criteria.results(store.jobs, store.profile, store.hasApplied),
      hasLength(1),
    );
    store.removeSearch(saved);
    expect(store.savedSearches, isEmpty);
  });

  test(
    'Search combines words, budget, urgency and transparent profile matches',
    () {
      final store = PlansolStore();
      final profile = WorkerProfile(
        name: 'Ana',
        district: 'Miraflores',
        specialties: [Category.garden],
        skills: ['repisas'],
      );
      expect(store.updateProfile(profile), isTrue);
      final recommendations = const JobSearch(
        forYou: true,
        sort: 'match',
      ).results(store.jobs, store.profile, store.hasApplied);
      expect(recommendations.first.id, 'garden');
      expect(jobMatchReasons(recommendations.first, profile), [
        'Tu especialidad',
        'En tu distrito',
      ]);
      expect(recommendations.map((job) => job.id), contains('shelves'));
      expect(recommendations.map((job) => job.id), isNot(contains('moving')));
      expect(
        const JobSearch(
          query: 'JARDIN miraflores',
          minAmount: 150,
          maxAmount: 200,
        ).results(store.jobs, profile, store.hasApplied).single.id,
        'garden',
      );
      expect(
        const JobSearch(
          urgentOnly: true,
          minAmount: 160,
        ).results(store.jobs, profile, store.hasApplied),
        isEmpty,
      );
      expect(
        const JobSearch(minAmount: 151, sort: 'low')
            .results(store.jobs, profile, store.hasApplied)
            .map((job) => job.amount),
        [180, 350],
      );
    },
  );

  test('Applications retain their submitted profile and can be withdrawn and resubmitted', () {
    final store = PlansolStore();
    final skills = ['Carpintería'];
    expect(
      store.updateProfile(
        WorkerProfile(
          name: 'Ana Torres',
          headline: 'Carpintera',
          experience: 'Tres años instalando muebles.',
          skills: skills,
        ),
      ),
      isTrue,
    );
    skills.add('Otro');
    expect(store.profile.skills, ['Carpintería']);
    final job = store.jobs.first;
    expect(apply(store, job), isTrue);
    final original = store.applications.single;
    expect(store.stageOf(original), ApplicationStage.submitted);
    expect(
      store.updateProfile(
        WorkerProfile(name: 'Ana Torres', headline: 'Nuevo perfil'),
      ),
      isTrue,
    );
    expect(original.profileHeadline, 'Carpintera');
    expect(original.skills, ['Carpintería']);
    expect(store.withdrawApplication(original), isTrue);
    expect(store.withdrawApplication(original), isFalse);
    expect(store.hasApplied(job), isFalse);
    expect(apply(store, job), isTrue);
    final current = store.applications.first;
    expect(current.id, isNot(original.id));
    store.proposeAgreement(job, 120, 'Instalar tres repisas.', 'Mañana');
    expect(store.stageOf(current), ApplicationStage.agreement);
    expect(store.stageOf(original), ApplicationStage.withdrawn);
    expect(store.withdrawApplication(current), isFalse);
    store.advanceAgreement(store.agreementFor(current)!);
    expect(store.stageOf(current), ApplicationStage.agreement);
  });

  test('Tracking only follows an agreement linked to that application', () {
    final store = PlansolStore();
    final job = store.jobs.firstWhere((job) => job.id == 'garden');
    expect(apply(store, job), isTrue);
    final application = store.applications.single;
    expect(store.stageOf(application), ApplicationStage.submitted);
    final incoming = Agreement(
      id: 'incoming-fixture',
      job: job,
      applicationId: application.id,
      amount: 180,
      scope: 'Podar el jardín',
    );
    store.agreements.insert(0, incoming);
    expect(store.stageOf(application), ApplicationStage.agreement);
    store.advanceAgreement(incoming);
    expect(store.stageOf(application), ApplicationStage.accepted);
    expect(incoming.acceptedAt, isNotNull);
    store.advanceAgreement(incoming);
    expect(store.stageOf(application), ApplicationStage.completed);
    expect(incoming.completedAt, isNotNull);
  });

  test(
    'Invalid profile contact and specialty do not replace the saved profile',
    () {
      final store = PlansolStore();
      expect(store.updateProfile(WorkerProfile(name: 'A')), isFalse);
      expect(store.updateProfile(WorkerProfile(phone: '1234')), isFalse);
      expect(store.updateProfile(WorkerProfile(email: 'invalid')), isFalse);
      expect(
        store.updateProfile(WorkerProfile(specialties: [Category.all])),
        isFalse,
      );
      expect(store.profile.name, 'Alex');
    },
  );

  testWidgets(
    'Profile can be edited on Android and its save button stays above the keyboard',
    (tester) async {
      final store = PlansolStore();
      await load(tester, store, width: 320);
      await tester.tap(find.byKey(const Key('open-profile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit-profile')));
      await tester.pumpAndSettle();
      await fill(tester, 'profile-name', 'Ana Torres');
      await fill(tester, 'profile-headline', 'Carpintera en Lima');
      final category = find.byKey(const Key('profile-category-repairs'));
      await reach(tester, category);
      await tester.tap(category);
      await fill(tester, 'profile-skills', 'Repisas, Armado de muebles');
      await fill(
        tester,
        'profile-experience',
        'Instalo muebles desde hace tres años.',
      );
      await fill(tester, 'profile-phone', '987 654 321');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final save = find.byKey(const Key('save-profile'));
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(844 - 280));
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(store.profile.name, 'Ana Torres');
      expect(store.profile.phone, '+51987654321');
      expect(store.profile.specialties, contains(Category.repairs));
      expect(store.profile.skills, ['Repisas', 'Armado de muebles']);
      expect(find.byType(EditProfilePage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Profile shortcut opens personal recommendations with an explanation',
    (tester) async {
      final store = PlansolStore();
      store.updateProfile(
        WorkerProfile(
          name: 'Ana',
          district: 'Miraflores',
          specialties: [Category.garden],
        ),
      );
      await load(tester, store);
      await tester.tap(find.byKey(const Key('open-profile')));
      await tester.pumpAndSettle();
      final shortcut = find.byKey(const Key('profile-for-you'));
      await reach(tester, shortcut);
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('for-you-filter')))
            .selected,
        isTrue,
      );
      expect(find.byType(JobCard), findsNWidgets(2));
      expect(find.text('Tu especialidad · En tu distrito'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 1024.0]) {
    testWidgets(
      'Long profile values fit at $width px and leaving the editor cancels edits',
      (tester) async {
        final store = PlansolStore();
        store.updateProfile(
          WorkerProfile(
            name: 'A' * 60,
            skills: ['B' * 40],
            district: 'San Juan de Lurigancho',
          ),
        );
        await load(tester, store, width: width);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('open-profile')));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, 1000));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit-profile')));
        await tester.pumpAndSettle();
        await fill(tester, 'profile-name', 'Cambio sin guardar');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(store.profile.name, 'A' * 60);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Saved search can be created, restored with filters and removed',
    (tester) async {
      final store = PlansolStore();
      await load(tester, store);
      await tester.ensureVisible(find.byKey(const Key('search-jobs')));
      await tester.enterText(find.byKey(const Key('search-jobs')), 'mudanza');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byIcon(Icons.tune_rounded));
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('filter-urgent')));
      await tester.tap(find.byKey(const Key('filter-urgent')));
      await tester.ensureVisible(find.byKey(const Key('filter-submit')));
      await tester.tap(find.byKey(const Key('filter-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Opciones de búsqueda'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('save-search')));
      await tester.tap(find.byKey(const Key('save-search')));
      await tester.pumpAndSettle();
      expect(store.savedSearches, hasLength(1));
      final saved = store.savedSearches.single;
      expect(saved.criteria.urgentOnly, isTrue);
      await tester.tap(find.text('Guardados'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(Key('restore-${saved.id}')));
      await tester.tap(find.byKey(Key('restore-${saved.id}')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('search-jobs')))
            .controller!
            .text,
        'mudanza',
      );
      expect(find.byType(JobCard), findsOneWidget);
      await tester.tap(find.text('Guardados'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('remove-${saved.id}')));
      await tester.pumpAndSettle();
      expect(store.savedSearches, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Applying reuses profile contact and supports tracking and confirmed withdrawal',
    (tester) async {
      final store = PlansolStore();
      store.updateProfile(
        WorkerProfile(
          name: 'Ana Torres',
          phone: '+51987654321',
          email: 'ana@example.com',
          headline: 'Carpintera',
          skills: ['Repisas'],
        ),
      );
      await load(tester, store);
      await tester.ensureVisible(find.byType(JobCard).first);
      await tester.tap(find.text(store.jobs.first.title));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('start-application')));
      await tester.tap(find.byKey(const Key('start-application')));
      await tester.pumpAndSettle();
      await fill(
        tester,
        'application-message',
        'Tengo herramientas y experiencia con repisas de madera.',
      );
      await tester.ensureVisible(find.byKey(const Key('application-phone')));
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('application-phone')))
            .controller!
            .text,
        '+51987654321',
      );
      await tester.ensureVisible(find.byKey(const Key('send-application')));
      await tester.tap(find.byKey(const Key('send-application')));
      await tester.pumpAndSettle();
      final application = store.applications.single;
      expect(application.email, 'ana@example.com');
      expect(application.profileName, 'Ana Torres');
      await tester.tap(find.byTooltip('Volver a trabajos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mi actividad'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(Key('track-${application.id}')));
      await tester.tap(find.byKey(Key('track-${application.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Seguimiento de propuesta'), findsOneWidget);
      expect(find.text('Propuesta enviada'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(Key('withdraw-${application.id}')));
      await tester.tap(find.byKey(Key('withdraw-${application.id}')));
      await tester.pumpAndSettle();
      expect(store.hasApplied(application.job), isTrue);
      await tester.tap(find.byKey(const Key('confirm-withdraw')));
      await tester.pumpAndSettle();
      expect(store.stageOf(application), ApplicationStage.withdrawn);
      expect(store.hasApplied(application.job), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
