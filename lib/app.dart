import 'package:flutter/material.dart';

import 'models.dart';
import 'location/lima_locations.dart';
import 'location/location_fields.dart';
import 'publishing/publish_flow.dart';
import 'sheets.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';
import 'career/profile_page.dart';
import 'career/application_tracking.dart';
import 'search/job_search.dart';
import 'jobs/job_details_page.dart';

class PlansolShell extends StatefulWidget {
  const PlansolShell({super.key, required this.store});
  final PlansolStore store;
  @override
  State<PlansolShell> createState() => _PlansolShellState();
}

class _PlansolShellState extends State<PlansolShell> {
  static const destinations = [
    NavigationDestination(
      icon: Icon(Icons.explore_outlined),
      selectedIcon: Icon(Icons.explore_rounded),
      label: 'Explorar',
    ),
    NavigationDestination(
      icon: Icon(Icons.work_outline_rounded),
      selectedIcon: Icon(Icons.work_rounded),
      label: 'Mi actividad',
    ),
    NavigationDestination(
      icon: Icon(Icons.handshake_outlined),
      selectedIcon: Icon(Icons.handshake_rounded),
      label: 'Acuerdos',
    ),
    NavigationDestination(
      icon: Icon(Icons.bookmark_border_rounded),
      selectedIcon: Icon(Icons.bookmark_rounded),
      label: 'Guardados',
    ),
  ];
  double navigationHeight(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(11) <= 11) return 64;
    final style = Theme.of(context).navigationBarTheme.labelTextStyle
        ?.resolve({WidgetState.selected});
    var labelHeight = 0.0;
    for (final destination in destinations) {
      final painter = TextPainter(
        text: TextSpan(text: destination.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: width / destinations.length - 8);
      if (painter.height > labelHeight) labelHeight = painter.height;
      painter.dispose();
    }
    final height = labelHeight + 48; // Icon, separation and vertical tap area.
    return height < 64 ? 64 : height;
  }

  final search = TextEditingController();
  final scroll = ScrollController();
  final searchFocus = FocusNode();
  int page = 0, activityTab = 0;
  Category category = Category.all;
  String? district;
  LimaZone? zone;
  String sort = 'recent';
  int maxBudget = 100000;
  int minBudget = 0;
  bool urgentOnly = false, excludeApplied = false, forYou = false;
  ApplicationStage? applicationFilter;
  AgreementStatus? agreementFilter;
  PlansolStore get store => widget.store;

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void navigate(int index) {
    setState(() => page = index);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> _openJob(Job job) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final showActivity = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: RouteSettings(name: '/jobs/${job.id}'),
        builder: (_) => JobDetailsPage(job: job, store: store),
      ),
    );
    if (!mounted) return;
    if (showActivity == true) {
      setState(() {
        activityTab = 0;
        applicationFilter = null;
      });
      navigate(1);
    } else {
      setState(() {});
    }
  }

  Future<void> publish() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        settings: const RouteSettings(name: 'publish'),
        builder: (_) => PublishFlow(store: store),
      ),
    );
    if (created == true && mounted) {
      setState(() {
        page = 1;
        activityTab = 1;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
      showToast(context, '¡Tu trabajo está publicado!');
    }
  }

  JobSearch get currentSearch => JobSearch(
    query: search.text.trim(),
    category: category,
    zone: zone,
    district: district,
    minAmount: minBudget,
    maxAmount: maxBudget,
    urgentOnly: urgentOnly,
    excludeApplied: excludeApplied,
    forYou: forYou,
    sort: sort,
  );

  List<Job> get filteredJobs =>
      currentSearch.results(store.jobs, store.profile, store.hasApplied);

  void _restoreSearch(JobSearch criteria) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      search.text = criteria.query;
      category = criteria.category;
      zone = criteria.zone;
      district = criteria.district;
      minBudget = criteria.minAmount;
      maxBudget = criteria.maxAmount;
      urgentOnly = criteria.urgentOnly;
      excludeApplied = criteria.excludeApplied;
      forYou = criteria.forYou;
      sort = criteria.sort;
      page = 0;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1000;
        final mobile = constraints.maxWidth < 600;
        return Scaffold(
          body: Row(
            children: [
              if (desktop) _sidebar(),
              Expanded(
                child: Column(
                  children: [
                    _toolbar(desktop),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scroll,
                        padding: EdgeInsets.fromLTRB(
                          mobile ? 20 : 32,
                          mobile ? 22 : 30,
                          mobile ? 20 : 32,
                          30,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            child: AnimatedSwitcher(
                              duration: motionDuration(context, 200),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position:
                                          Tween<Offset>(
                                            begin: const Offset(0, .015),
                                            end: Offset.zero,
                                          ).animate(
                                            CurvedAnimation(
                                              parent: animation,
                                              curve: Curves.easeOut,
                                            ),
                                          ),
                                      child: child,
                                    ),
                                  ),
                              child: KeyedSubtree(
                                key: ValueKey(page),
                                child: switch (page) {
                                  0 => _explore(mobile),
                                  1 => _activity(),
                                  2 => _agreements(),
                                  _ => _saved(),
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  height: navigationHeight(context, constraints.maxWidth),
                  selectedIndex: page,
                  backgroundColor: Palette.white,
                  indicatorColor: Colors.transparent,
                  onDestinationSelected: navigate,
                  destinations: destinations,
                ),
        );
      },
    ),
  );

  Widget _sidebar() => Container(
    width: 208,
    decoration: const BoxDecoration(
      color: Palette.white,
      border: Border(right: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Brand(),
            const SizedBox(height: 8),
            const Text(
              'Lima, Perú',
              style: TextStyle(fontSize: 12, color: Palette.muted),
            ),
            const SizedBox(height: 40),
            _navItem(0, 'Explorar trabajos', Icons.search_rounded),
            _navItem(1, 'Mi actividad', Icons.work_outline_rounded),
            _navItem(
              2,
              'Mis acuerdos',
              Icons.handshake_outlined,
              count: store.agreements
                  .where((a) => a.status == AgreementStatus.pending)
                  .length,
            ),
            _navItem(3, 'Guardados', Icons.bookmark_border_rounded),
            TextButton.icon(
              onPressed: _profile,
              icon: const Icon(Icons.person_outline_rounded, size: 20),
              label: const Text('Mi perfil laboral'),
            ),
            const Spacer(),
            TextButton(
              onPressed: _howItWorks,
              child: const Text('Cómo funciona'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Plansol · 0.3',
              style: TextStyle(fontSize: 11, color: Palette.muted),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _navItem(int index, String label, IconData icon, {int count = 0}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: page == index ? Palette.sage : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () => navigate(index),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: page == index ? Palette.ink : Palette.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: page == index
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: page == index ? Palette.ink : Palette.muted,
                      ),
                    ),
                  ),
                  if (count > 0)
                    Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Palette.yellow,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _toolbar(bool desktop) => Container(
    padding: EdgeInsets.symmetric(horizontal: desktop ? 32 : 16),
    decoration: const BoxDecoration(
      color: Palette.paper,
      border: Border(bottom: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: desktop ? 68 : 60,
        child: Row(
          children: [
            if (!desktop)
              const Brand(small: true)
            else
              Text(
                ['Explorar', 'Mi actividad', 'Acuerdos', 'Guardados'][page],
                style: const TextStyle(fontSize: 13, color: Palette.muted),
              ),
            const Spacer(),
            if (desktop)
              FilledButton.icon(
                onPressed: publish,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Publicar trabajo'),
              )
            else
              IconButton(
                onPressed: publish,
                tooltip: 'Publicar un trabajo',
                style: IconButton.styleFrom(
                  backgroundColor: Palette.ink,
                  foregroundColor: Palette.white,
                ),
                icon: const Icon(Icons.add_rounded, size: 22),
              ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: _notifications,
              tooltip: 'Novedades',
              icon: Badge(
                smallSize: 5,
                backgroundColor: Palette.clay,
                isLabelVisible: store.agreements.any(
                  (a) => a.status == AgreementStatus.pending && !a.sentByMe,
                ),
                child: const Icon(Icons.notifications_none_rounded, size: 22),
              ),
            ),
            const SizedBox(width: 5),
            Tooltip(
              message: 'Mi perfil',
              child: InkWell(
                key: const Key('open-profile'),
                onTap: _profile,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: PersonAvatar(
                    initials: store.profile.initials,
                    color: Palette.sage,
                    size: 32,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  List<(String, String, VoidCallback)> get activeFilters => [
    if (category != Category.all)
      (
        'category',
        category.label,
        () => setState(() => category = Category.all),
      ),
    if (zone != null)
      (
        'zone',
        zone!.label,
        () => setState(() {
          zone = null;
          district = null;
        }),
      ),
    if (district != null)
      ('district', district!, () => setState(() => district = null)),
    if (minBudget > 0 || maxBudget < 100000)
      (
        'budget',
        '${minBudget > 0 ? 'Desde S/ $minBudget' : 'Cualquier monto'}${maxBudget < 100000 ? ' · Hasta S/ $maxBudget' : ''}',
        () => setState(() {
          minBudget = 0;
          maxBudget = 100000;
        }),
      ),
    if (urgentOnly)
      ('urgent', 'Para hoy', () => setState(() => urgentOnly = false)),
    if (excludeApplied)
      ('applied', 'Sin postular', () => setState(() => excludeApplied = false)),
    if (forYou)
      ('profile', 'Según mi perfil', () => setState(() => forYou = false)),
  ];

  Widget _explore(bool mobile) {
    final jobs = filteredJobs;
    final filters = activeFilters;
    final saved = store.savedSearches.any(
      (item) => item.criteria.signature == currentSearch.signature,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Trabajos en Lima',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              key: const Key('choose-community'),
              onPressed: _chooseLocation,
              icon: const Icon(Icons.location_on_outlined, size: 17),
              label: Text(
                district != null
                    ? '$district, Lima'
                    : zone?.label ?? 'Toda Lima',
              ),
            ),
            TextButton.icon(
              onPressed: publish,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Publicar trabajo'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('search-jobs'),
          controller: search,
          focusNode: searchFocus,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => searchFocus.unfocus(),
          decoration: InputDecoration(
            hintText: 'Oficio, trabajo o distrito',
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: Palette.muted,
              size: 21,
            ),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    onPressed: () {
                      search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('open-filters'),
              onPressed: _filters,
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(
                filters.isEmpty ? 'Filtros' : 'Filtros (${filters.length})',
              ),
            ),
            FilterChip(
              key: const Key('for-you-filter'),
              label: const Text('Para ti'),
              selected: forYou,
              onSelected: (value) => setState(() {
                forYou = value;
                if (value) sort = 'match';
              }),
            ),
            PopupMenuButton<String>(
              key: const Key('search-options'),
              tooltip: 'Opciones de búsqueda',
              onSelected: (value) {
                if (value == 'save') {
                  store.saveSearch(currentSearch);
                  showToast(
                    context,
                    'Búsqueda guardada. La encontrarás en Guardados.',
                  );
                } else {
                  _restoreSearch(const JobSearch());
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('save-search'),
                  value: 'save',
                  enabled: !saved,
                  child: Text(
                    saved ? 'Búsqueda ya guardada' : 'Guardar búsqueda',
                  ),
                ),
                if (filters.isNotEmpty || search.text.isNotEmpty)
                  const PopupMenuItem(
                    value: 'clear',
                    child: Text('Limpiar búsqueda y filtros'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: Category.values
                .map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(c.label),
                      selected: c == category,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => category = c),
                      backgroundColor: Colors.transparent,
                      selectedColor: Palette.ink,
                      side: BorderSide(
                        color: c == category ? Palette.ink : Colors.transparent,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c == category ? Palette.white : Palette.muted,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        if (filters.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: filters
                .map(
                  (filter) => TextButton.icon(
                    key: Key('active-filter-${filter.$1}'),
                    onPressed: filter.$3,
                    style: TextButton.styleFrom(
                      backgroundColor: Palette.sage,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: Text(
                      filter.$2,
                      semanticsLabel: 'Quitar filtro: ${filter.$2}',
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (forYou)
          TextButton(
            onPressed: _profile,
            child: Text('Editar perfil · ${store.profile.district}'),
          ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${jobs.length} ${jobs.length == 1 ? 'trabajo' : 'trabajos'}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            PopupMenuButton<String>(
              initialValue: sort,
              tooltip: 'Ordenar trabajos',
              onSelected: (value) => setState(() => sort = value),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'recent', child: Text('Más recientes')),
                PopupMenuItem(
                  value: 'match',
                  child: Text('Mejor coincidencia'),
                ),
                PopupMenuItem(value: 'high', child: Text('Mayor presupuesto')),
                PopupMenuItem(value: 'low', child: Text('Menor presupuesto')),
              ],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Text(
                        switch (sort) {
                          'match' => 'Mejor coincidencia',
                          'high' => 'Mayor monto',
                          'low' => 'Menor monto',
                          _ => 'Más recientes',
                        },
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Palette.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.unfold_more_rounded,
                      size: 18,
                      color: Palette.muted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (store.jobs.isEmpty)
          EmptyState(
            icon: Icons.work_outline_rounded,
            title: 'Todavía no hay trabajos',
            message: 'Publica el primer trabajo de tu comunidad.',
            action: FilledButton(
              onPressed: publish,
              child: const Text('Publicar un trabajo'),
            ),
          )
        else if (jobs.isEmpty)
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Sin coincidencias',
            message: 'Ningún trabajo coincide con esta búsqueda. Cambia una palabra o quita un filtro.',
            action: OutlinedButton(
              onPressed: () => _restoreSearch(const JobSearch()),
              child: const Text('Limpiar búsqueda y filtros'),
            ),
          )
        else
          _jobGrid(jobs),
        const SizedBox(height: 18),
        const Text(
          'Las publicaciones iniciales son ejemplos.',
          style: TextStyle(fontSize: 11, color: Palette.muted),
        ),
      ],
    );
  }

  Widget _jobGrid(List<Job> jobs) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.white,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (final job in jobs) ...[
            if (page == 0 &&
                forYou &&
                jobMatchReasons(job, store.profile).isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    jobMatchReasons(job, store.profile).join(' · '),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Palette.olive,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            JobCard(
              job: job,
              hasDraft: store.applicationDraftFor(job) != null,
              saved: store.savedIds.contains(job.id),
              onSave: () => store.toggleSaved(job),
              onOpen: () => _openJob(job),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _step(String number, String title, String description) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          number,
          style: heading(
            19,
            color: Palette.clay,
          ).copyWith(fontStyle: FontStyle.italic),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Palette.muted,
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _activity() {
    final published = store.jobs.where((job) => job.isMine).toList();
    final applications = store.applications
        .where(
          (application) =>
              applicationFilter == null ||
              store.stageOf(application) == applicationFilter,
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          'Mi actividad',
          subtitle: 'Las propuestas que envías y los trabajos que publicas.',
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text('Mis propuestas (${store.applications.length})'),
              selected: activityTab == 0,
              onSelected: (_) => setState(() => activityTab = 0),
            ),
            ChoiceChip(
              label: Text('Mis publicaciones (${published.length})'),
              selected: activityTab == 1,
              onSelected: (_) => setState(() => activityTab = 1),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (activityTab == 0 && store.applications.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: applicationFilter == null,
                  onSelected: (_) => setState(() => applicationFilter = null),
                ),
                ...ApplicationStage.values.map(
                  (stage) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      key: Key('application-filter-${stage.name}'),
                      label: Text(stage.label),
                      selected: applicationFilter == stage,
                      onSelected: (_) =>
                          setState(() => applicationFilter = stage),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (activityTab == 1)
          if (published.isEmpty)
            EmptyState(
              icon: Icons.add_business_outlined,
              title: 'Aún no has publicado trabajos',
              message: 'Publica lo que necesitas hacer. Puedes empezar con los detalles básicos y acordar el resto.',
              action: FilledButton(
                onPressed: publish,
                child: const Text('Publicar un trabajo'),
              ),
            )
          else
            _jobGrid(published)
        else if (store.applications.isEmpty)
          EmptyState(
            icon: Icons.waving_hand_outlined,
            title: 'Aún no has postulado',
            message: 'Encuentra un trabajo que te guste y envía una propuesta. No necesitas un currículum complicado.',
            action: FilledButton(
              onPressed: () => navigate(0),
              child: const Text('Explorar trabajos'),
            ),
          )
        else if (applications.isEmpty)
          const EmptyState(
            icon: Icons.filter_list_off_rounded,
            title: 'Sin propuestas en este estado',
            message: 'Elige otro estado para revisar tus propuestas.',
          )
        else
          ...applications.map((application) => _applicationCard(application)),
      ],
    );
  }

  Widget _applicationCard(Application application) {
    final proposed = store.agreementFor(application) != null;
    final stage = store.stageOf(application);
    final withdrawn = stage == ApplicationStage.withdrawn;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Palette.white,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pill(
            stage.label,
            icon: withdrawn ? Icons.undo_rounded : Icons.send_outlined,
            color: withdrawn ? Palette.peach : Palette.sage,
          ),
          const SizedBox(height: 8),
          Text(
            'Enviada el ${shortDate(application.submittedAt)}',
            style: const TextStyle(fontSize: 11, color: Palette.muted),
          ),
          const SizedBox(height: 14),
          Text(
            application.job.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 9),
          Text(
            'Para ${application.job.owner} · ${application.job.location}',
            style: const TextStyle(color: Palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Text(
            application.message,
            style: const TextStyle(color: Palette.muted),
          ),
          const SizedBox(height: 14),
          SelectableText(
            'Teléfono: ${application.phone}',
            style: const TextStyle(fontSize: 12, color: Palette.olive),
          ),
          if (application.email != null) ...[
            const SizedBox(height: 5),
            SelectableText(
              'Correo: ${application.email}',
              style: const TextStyle(fontSize: 12, color: Palette.olive),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 18,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Tu propuesta: S/ ${application.amount}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              OutlinedButton.icon(
                key: Key('track-${application.id}'),
                onPressed: () => openSheet(
                  context,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetTitle(
                        'Seguimiento de propuesta',
                        eyebrow: 'SEGUIMIENTO',
                      ),
                      const SizedBox(height: 24),
                      ApplicationTracking(
                        application: application,
                        store: store,
                      ),
                    ],
                  ),
                ),
                icon: const Icon(Icons.timeline_rounded, size: 18),
                label: const Text('Ver seguimiento'),
              ),
              if (!withdrawn)
                OutlinedButton(
                  onPressed: proposed
                      ? () => navigate(2)
                      : () async {
                          final sent = await openSheet<bool>(
                            context,
                            ProposeAgreementSheet(
                              application: application,
                              store: store,
                            ),
                          );
                          if (sent == true && mounted) {
                            navigate(2);
                            showToast(
                              context,
                              'Propuesta de acuerdo creada. Pendiente de la otra persona.',
                            );
                          }
                        },
                  child: Text(proposed ? 'Ver acuerdo' : 'Proponer un acuerdo'),
                ),
              if (withdrawn)
                TextButton(
                  onPressed: () => _openJob(application.job),
                  child: const Text('Volver a postular'),
                ),
              if (!proposed && !withdrawn)
                TextButton(
                  key: Key('withdraw-${application.id}'),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('¿Retirar esta propuesta?'),
                        content: const Text(
                          'Quedará en tu historial como retirada. Podrás volver a postular más adelante.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Conservar'),
                          ),
                          FilledButton(
                            key: const Key('confirm-withdraw'),
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Retirar propuesta'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true &&
                        mounted &&
                        store.withdrawApplication(application)) {
                      showToast(context, 'Propuesta retirada.');
                    }
                  },
                  child: const Text('Retirar propuesta'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _agreements() {
    final agreements = store.agreements
        .where((a) => agreementFilter == null || a.status == agreementFilter)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          'Mis acuerdos',
          subtitle: 'Revisa las condiciones y el estado de cada trabajo.',
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todos'),
              selected: agreementFilter == null,
              onSelected: (_) => setState(() => agreementFilter = null),
            ),
            ...AgreementStatus.values.map(
              (status) => ChoiceChip(
                label: Text(switch (status) {
                  AgreementStatus.pending => 'Pendientes',
                  AgreementStatus.active => 'En marcha',
                  AgreementStatus.done => 'Completados',
                }),
                selected: agreementFilter == status,
                onSelected: (_) => setState(() => agreementFilter = status),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        if (agreements.isEmpty)
          const EmptyState(
            icon: Icons.handshake_outlined,
            title: 'Aquí se construye la confianza',
            message: 'Cuando acuerdes un trabajo, podrás revisar sus condiciones y seguir su progreso aquí.',
          )
        else
          ...agreements.map(
            (agreement) => Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Palette.white,
                border: Border.all(color: Palette.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => openSheet(
                    context,
                    AgreementSheet(agreement: agreement, store: store),
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Pill(
                              switch (agreement.status) {
                                AgreementStatus.pending => 'Por aceptar',
                                AgreementStatus.active => 'En marcha',
                                AgreementStatus.done => 'Completado',
                              },
                              color: agreement.status == AgreementStatus.pending
                                  ? Palette.peach
                                  : Palette.sage,
                              foreground:
                                  agreement.status == AgreementStatus.pending
                                  ? Palette.clay
                                  : Palette.olive,
                              icon: Icons.handshake_outlined,
                            ),
                            const Spacer(),
                            if (agreement.id == 'demo-agreement')
                              const SmallLabel('EJEMPLO'),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(agreement.job.title, style: heading(21)),
                        const SizedBox(height: 10),
                        Text(
                          'Con ${agreement.job.owner} · ${agreement.when}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Palette.muted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Text(
                              'S/ ${agreement.amount}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            const Text(
                              'Revisar acuerdo',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 20),
        const Text(
          'En esta primera versión, los acuerdos son una demostración del flujo.',
          style: TextStyle(color: Palette.muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _saved() {
    final jobs = store.jobs
        .where((job) => store.savedIds.contains(job.id))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          'Guardados',
          subtitle: 'Tus trabajos favoritos y búsquedas, siempre a mano.',
        ),
        const SizedBox(height: 26),
        Text('Búsquedas guardadas', style: heading(18)),
        const SizedBox(height: 12),
        if (store.savedSearches.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Palette.sage,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Configura tus filtros en Explorar y toca Guardar búsqueda para retomarla desde aquí.',
              style: TextStyle(color: Palette.olive),
            ),
          )
        else
          ...store.savedSearches.map((saved) {
            final count = saved.criteria
                .results(store.jobs, store.profile, store.hasApplied)
                .length;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Palette.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Palette.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Icon(
                          Icons.manage_search_rounded,
                          color: Palette.olive,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            saved.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('remove-${saved.id}'),
                        tooltip: 'Eliminar búsqueda',
                        onPressed: () => store.removeSearch(saved),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: Key('restore-${saved.id}'),
                    onPressed: () => _restoreSearch(saved.criteria),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: Text('Ver resultados ($count)'),
                  ),
                ],
              ),
            );
          }),
        const SizedBox(height: 10),
        const Text(
          'Las búsquedas se actualizan al abrirlas durante esta sesión. No envían notificaciones.',
          style: TextStyle(color: Palette.muted, fontSize: 11),
        ),
        const SizedBox(height: 28),
        Text('Trabajos guardados', style: heading(18)),
        const SizedBox(height: 16),
        if (jobs.isEmpty)
          EmptyState(
            icon: Icons.bookmark_border_rounded,
            title: 'Guarda una próxima oportunidad',
            message: 'Toca el marcador de un trabajo para encontrarlo después en este espacio.',
            action: FilledButton(
              onPressed: () => navigate(0),
              child: const Text('Encontrar un trabajo'),
            ),
          )
        else
          _jobGrid(jobs),
      ],
    );
  }

  Future<void> _chooseLocation() async {
    final current =
        LimaLocations.find(store.location) ?? LimaLocations.districts.first;
    var draftZone = current.zone;
    String? draftDistrict = current.name;
    final locationForm = GlobalKey<FormState>();
    final selected = await openSheet<LimaDistrict>(
      context,
      StatefulBuilder(
        builder: (context, update) => Form(
          key: locationForm,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetTitle(
                'Elige tu distrito',
                eyebrow: 'TU UBICACIÓN EN LIMA',
              ),
              const SizedBox(height: 12),
              const Text(
                'Elige tu zona y distrito para explorar los trabajos de tu comunidad.',
                style: TextStyle(color: Palette.muted),
              ),
              const SizedBox(height: 24),
              LimaLocationFields(
                keyPrefix: 'community',
                zone: draftZone,
                district: draftDistrict,
                onZoneChanged: (value) {
                  if (value != null) {
                    update(() {
                      draftZone = value;
                      draftDistrict = null;
                    });
                  }
                },
                onDistrictChanged: (value) =>
                    update(() => draftDistrict = value),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('community-location-submit'),
                  onPressed: () {
                    if (!locationForm.currentState!.validate()) return;
                    Navigator.pop(context, LimaLocations.find(draftDistrict));
                  },
                  child: const Text('Usar esta ubicación'),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'La dirección exacta se añade al publicar cada trabajo.',
                style: TextStyle(fontSize: 11, color: Palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    store.setLocation(selected.name);
    setState(() {
      zone = selected.zone;
      district = selected.name;
      page = 0;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> _filters() async {
    var draftZone = zone;
    var draftDistrict = district;
    var draftBudget = maxBudget.clamp(0, 1000);
    var draftMin = minBudget.clamp(0, draftBudget);
    var draftUrgent = urgentOnly;
    var draftExclude = excludeApplied;
    final applied = await openSheet<bool>(
      context,
      StatefulBuilder(
        builder: (context, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetTitle('Filtrar trabajos', eyebrow: 'FILTRAR TRABAJOS'),
            const SizedBox(height: 24),
            LimaLocationFields(
              keyPrefix: 'filter',
              zone: draftZone,
              district: draftDistrict,
              allowAny: true,
              onZoneChanged: (value) => update(() {
                draftZone = value;
                draftDistrict = null;
              }),
              onDistrictChanged: (value) => update(() {
                draftDistrict = value;
                if (value != null) draftZone = LimaLocations.find(value)!.zone;
              }),
            ),
            const SizedBox(height: 26),
            Text(
              'Desde S/ $draftMin · ${draftBudget == 1000 ? 'sin límite máximo' : 'hasta S/ $draftBudget'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            RangeSlider(
              key: const Key('budget-range'),
              values: RangeValues(draftMin.toDouble(), draftBudget.toDouble()),
              min: 0,
              max: 1000,
              divisions: 20,
              labels: RangeLabels(
                'S/ $draftMin',
                draftBudget == 1000 ? 'Sin límite' : 'S/ $draftBudget',
              ),
              onChanged: (value) => update(() {
                draftMin = value.start.round();
                draftBudget = value.end.round();
              }),
            ),
            SwitchListTile.adaptive(
              key: const Key('filter-urgent'),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Solo trabajos para hoy',
                style: TextStyle(fontSize: 14),
              ),
              value: draftUrgent,
              onChanged: (value) => update(() => draftUrgent = value),
            ),
            SwitchListTile.adaptive(
              key: const Key('filter-not-applied'),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ocultar donde ya postulé',
                style: TextStyle(fontSize: 14),
              ),
              value: draftExclude,
              onChanged: (value) => update(() => draftExclude = value),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      zone = null;
                      district = null;
                      maxBudget = 100000;
                      minBudget = 0;
                      urgentOnly = false;
                      excludeApplied = false;
                    });
                    Navigator.pop(context, false);
                  },
                  child: const Text('Restablecer'),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('filter-submit'),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Aplicar filtros'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        zone = draftZone;
        district = draftDistrict;
        maxBudget = draftBudget == 1000 ? 100000 : draftBudget;
        minBudget = draftMin;
        urgentOnly = draftUrgent;
        excludeApplied = draftExclude;
      });
    }
  }

  void _howItWorks() => openSheet(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SheetTitle(
          'Cómo funciona Plansol',
          eyebrow: 'BIENVENIDO A PLANSOL',
        ),
        const SizedBox(height: 24),
        _step(
          '01',
          '¿Necesitas una mano?',
          'Publica qué necesitas, dónde y tu presupuesto. Puedes coordinar los detalles después.',
        ),
        _step(
          '02',
          '¿Tienes buenas manos?',
          'Explora trabajos y envía una propuesta con tu monto y una breve presentación.',
        ),
        _step(
          '03',
          'Un buen acuerdo para empezar',
          'Define qué incluye el trabajo, cuándo se hará y cuánto se pagará. Ambas personas deben aceptar.',
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Palette.sage,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Estás probando un prototipo. Las personas y publicaciones son ejemplos; los cambios duran esta sesión.',
            style: TextStyle(fontSize: 12, color: Palette.olive),
          ),
        ),
      ],
    ),
  );

  void _notifications() => openSheet(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SheetTitle('Novedades', eyebrow: 'NOVEDADES'),
        const SizedBox(height: 18),
        ...store.agreements
            .where((a) => a.status == AgreementStatus.pending && !a.sentByMe)
            .map(
              (agreement) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.handshake_outlined,
                  color: Palette.olive,
                ),
                title: Text(
                  '${agreement.job.owner} te propuso un acuerdo',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Ejemplo · Toca para revisar las condiciones',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(context);
                  navigate(2);
                  openSheet(
                    context,
                    AgreementSheet(agreement: agreement, store: store),
                  );
                },
              ),
            ),
        if (!store.agreements.any(
          (a) => a.status == AgreementStatus.pending && !a.sentByMe,
        ))
          const EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'Todo al día',
            message:
                'Las novedades de tus trabajos y acuerdos aparecerán aquí.',
          ),
        const SizedBox(height: 14),
      ],
    ),
  );

  Future<void> _profile() async {
    final showJobs = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => ProfilePage(store: store)));
    if (showJobs == true && mounted) {
      _restoreSearch(const JobSearch(forYou: true, sort: 'match'));
    }
  }
}
