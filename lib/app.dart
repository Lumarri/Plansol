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

class PlansolShell extends StatefulWidget {
  const PlansolShell({super.key, required this.store});
  final PlansolStore store;
  @override
  State<PlansolShell> createState() => _PlansolShellState();
}

class _PlansolShellState extends State<PlansolShell> {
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
                            constraints: const BoxConstraints(maxWidth: 1390),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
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
                  height: 72,
                  selectedIndex: page,
                  backgroundColor: Palette.white,
                  indicatorColor: Palette.sage,
                  onDestinationSelected: navigate,
                  destinations: const [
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
                  ],
                ),
        );
      },
    ),
  );

  Widget _sidebar() => Container(
    width: 224,
    decoration: const BoxDecoration(
      color: Palette.white,
      border: Border(right: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(23, 29, 23, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Brand(),
            const SizedBox(height: 7),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'Buenas manos, buenos acuerdos.',
                style: TextStyle(color: Palette.muted, fontSize: 9.5),
              ),
            ),
            const SizedBox(height: 51),
            const Padding(
              padding: EdgeInsets.only(left: 14),
              child: SmallLabel('TU ESPACIO'),
            ),
            const SizedBox(height: 14),
            _navItem(0, 'Explorar trabajos', Icons.explore_outlined),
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
            if (MediaQuery.sizeOf(context).height >= 740)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Palette.paper,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SunMark(size: 30, color: Palette.olive),
                    const SizedBox(height: 11),
                    Text(
                      'Todos tenemos\nalgo que aportar.',
                      style: editorial(18),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Tu próximo buen comienzo puede estar muy cerca.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                        height: 1.7,
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _howItWorks,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Text(
                              'Conoce Plansol',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_outward_rounded, size: 14),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 22),
            const Row(
              children: [
                Icon(Icons.circle, size: 6, color: Palette.clay),
                SizedBox(width: 7),
                Text(
                  'PROTOTIPO · V.02',
                  style: TextStyle(
                    fontSize: 9,
                    color: Palette.muted,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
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
    padding: EdgeInsets.symmetric(horizontal: desktop ? 32 : 12),
    decoration: const BoxDecoration(
      color: Palette.white,
      border: Border(bottom: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: desktop ? 88 : 76,
        child: Row(
          children: [
            if (!desktop)
              const Brand(small: true)
            else ...[
              if (MediaQuery.sizeOf(context).width >= 1280) ...[
                const Icon(
                  Icons.wb_sunny_outlined,
                  size: 18,
                  color: Palette.olive,
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'Qué bueno verte, ${store.profile.name.split(' ').first}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 26),
              ],
              TextButton.icon(
                onPressed: _chooseLocation,
                icon: const Icon(Icons.location_on_outlined, size: 16),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(store.location, style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 5),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
                  ],
                ),
              ),
            ],
            const Spacer(),
            if (desktop)
              FilledButton.icon(
                onPressed: publish,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Publicar un trabajo'),
              )
            else
              IconButton(
                onPressed: publish,
                tooltip: 'Publicar un trabajo',
                style: IconButton.styleFrom(
                  backgroundColor: Palette.ink,
                  foregroundColor: Palette.white,
                ),
                icon: const Icon(Icons.add_rounded),
              ),
            SizedBox(width: desktop ? 17 : 7),
            IconButton(
              onPressed: _notifications,
              tooltip: 'Novedades',
              icon: Badge(
                smallSize: 6,
                backgroundColor: Palette.clay,
                isLabelVisible: store.agreements.any(
                  (a) => a.status == AgreementStatus.pending && !a.sentByMe,
                ),
                child: const Icon(Icons.notifications_none_rounded, size: 23),
              ),
            ),
            const SizedBox(width: 5),
            Tooltip(
              message: 'Mi perfil',
              child: InkWell(
                key: const Key('open-profile'),
                onTap: _profile,
                borderRadius: BorderRadius.circular(30),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: PersonAvatar(
                    initials: store.profile.initials,
                    color: const Color(0xFFE9D6BD),
                    size: 34,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _explore(bool mobile) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (mobile) ...[
        InkWell(
          onTap: _chooseLocation,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: Palette.olive,
              ),
              const SizedBox(width: 5),
              Text(
                store.location,
                style: const TextStyle(fontSize: 11, color: Palette.olive),
              ),
              const Icon(Icons.expand_more, size: 16),
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
      const SmallLabel('PERSONAS REALES. NUEVAS OPORTUNIDADES.'),
      const SizedBox(height: 10),
      Text(
        'Un buen día para hacer equipo.',
        style: editorial(mobile ? 31 : 35),
      ),
      const SizedBox(height: 8),
      const Text(
        'Trabajos de todos los días. Acuerdos que dan tranquilidad.',
        style: TextStyle(color: Palette.muted, fontSize: 12.5),
      ),
      const SizedBox(height: 26),
      LayoutBuilder(
        builder: (context, constraints) {
          final showRail = constraints.maxWidth >= 1080;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HeroBanner(
                      onExplore: () {
                        searchFocus.requestFocus();
                        scroll.animateTo(
                          mobile ? 350 : 310,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                        );
                      },
                    ),
                    const SizedBox(height: 27),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('search-jobs'),
                            controller: search,
                            focusNode: searchFocus,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: mobile
                                  ? '¿Qué trabajo estás buscando?'
                                  : 'Busca un trabajo, una habilidad o un distrito...',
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
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 54,
                          child: OutlinedButton(
                            onPressed: _filters,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Palette.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Badge(
                                  isLabelVisible:
                                      zone != null ||
                                      district != null ||
                                      maxBudget != 100000 ||
                                      minBudget > 0 ||
                                      urgentOnly ||
                                      excludeApplied,
                                  backgroundColor: Palette.clay,
                                  child: const Icon(
                                    Icons.tune_rounded,
                                    size: 20,
                                  ),
                                ),
                                if (!mobile) ...[
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Filtros',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: Category.values
                            .map(
                              (c) => Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: ChoiceChip(
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        c.icon,
                                        size: 15,
                                        color: c == category
                                            ? Palette.white
                                            : Palette.olive,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(c.label),
                                    ],
                                  ),
                                  selected: c == category,
                                  showCheckmark: false,
                                  onSelected: (_) =>
                                      setState(() => category = c),
                                  backgroundColor: Palette.white,
                                  selectedColor: Palette.ink,
                                  side: BorderSide(
                                    color: c == category
                                        ? Palette.ink
                                        : Palette.line,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 11,
                                    color: c == category
                                        ? Palette.white
                                        : Palette.ink,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 9,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          key: const Key('for-you-filter'),
                          avatar: const Icon(
                            Icons.auto_awesome_outlined,
                            size: 17,
                          ),
                          label: const Text('Para ti'),
                          selected: forYou,
                          onSelected: (value) => setState(() {
                            forYou = value;
                            if (value) sort = 'match';
                          }),
                        ),
                        TextButton.icon(
                          key: const Key('save-search'),
                          onPressed:
                              store.savedSearches.any(
                                (saved) =>
                                    saved.criteria.signature ==
                                    currentSearch.signature,
                              )
                              ? null
                              : () {
                                  store.saveSearch(currentSearch);
                                  showToast(
                                    context,
                                    'Búsqueda guardada. La encontrarás en Guardados.',
                                  );
                                },
                          icon: const Icon(
                            Icons.bookmark_add_outlined,
                            size: 17,
                          ),
                          label: Text(
                            store.savedSearches.any(
                                  (saved) =>
                                      saved.criteria.signature ==
                                      currentSearch.signature,
                                )
                                ? 'Búsqueda guardada'
                                : 'Guardar búsqueda',
                          ),
                        ),
                      ],
                    ),
                    if (forYou) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Según tus oficios, habilidades y distrito (${store.profile.district}).',
                        style: const TextStyle(
                          color: Palette.olive,
                          fontSize: 12,
                        ),
                      ),
                      TextButton(
                        onPressed: _profile,
                        child: const Text('Ajustar mi perfil'),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Trabajos cerca de ti',
                            style: editorial(mobile ? 23 : 26),
                          ),
                        ),
                        PopupMenuButton<String>(
                          initialValue: sort,
                          tooltip: 'Ordenar trabajos',
                          onSelected: (v) => setState(() => sort = v),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'recent',
                              child: Text('Más recientes'),
                            ),
                            PopupMenuItem(
                              value: 'match',
                              child: Text('Mejor coincidencia'),
                            ),
                            PopupMenuItem(
                              value: 'high',
                              child: Text('Mayor presupuesto'),
                            ),
                            PopupMenuItem(
                              value: 'low',
                              child: Text('Menor presupuesto'),
                            ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                Text(
                                  sort == 'match'
                                      ? 'Para tu perfil'
                                      : sort == 'recent'
                                      ? 'Recientes'
                                      : sort == 'high'
                                      ? 'Mayor monto'
                                      : 'Menor monto',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Palette.muted,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: Palette.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${filteredJobs.length} oportunidades para empezar algo bueno',
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 19),
                    if (filteredJobs.isEmpty)
                      EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Todavía no hay coincidencias',
                        message: 'Prueba otra palabra o amplía los filtros. Tu próxima oportunidad puede estar cerca.',
                        action: OutlinedButton(
                          onPressed: () => setState(() {
                            search.clear();
                            category = Category.all;
                            district = null;
                            zone = null;
                            maxBudget = 100000;
                            minBudget = 0;
                            urgentOnly = false;
                            excludeApplied = false;
                            forYou = false;
                          }),
                          child: const Text('Ver todos los trabajos'),
                        ),
                      )
                    else
                      _jobGrid(filteredJobs),
                    const SizedBox(height: 28),
                    const Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SunMark(size: 18, color: Palette.olive),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Las grandes cosas empiezan con una mano.',
                              style: TextStyle(
                                color: Palette.muted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (showRail) ...[
                const SizedBox(width: 28),
                SizedBox(width: 254, child: _communityRail()),
              ],
            ],
          );
        },
      ),
    ],
  );

  Widget _jobGrid(List<Job> jobs) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1080
          ? 3
          : constraints.maxWidth >= 610
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 16) / columns;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: jobs
            .map(
              (job) => SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (page == 0 &&
                        forYou &&
                        jobMatchReasons(job, store.profile).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, bottom: 8),
                        child: Text(
                          jobMatchReasons(job, store.profile).join(' · '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Palette.olive,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    JobCard(
                      job: job,
                      saved: store.savedIds.contains(job.id),
                      onSave: () => store.toggleSaved(job),
                      onOpen: () => openSheet(
                        context,
                        JobDetails(job: job, store: store),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      );
    },
  );

  Widget _communityRail() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(23),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SmallLabel('ASÍ DE SIMPLE'),
            const SizedBox(height: 17),
            Text('Menos vueltas.\nMás manos a la obra.', style: editorial(23)),
            const SizedBox(height: 25),
            _step(
              '01',
              'Publica o encuentra',
              'Una necesidad, un talento.\nAquí se encuentran.',
            ),
            _step(
              '02',
              'Conversen y acuerden',
              'El qué, el cuándo y el cuánto.\nTodo claro desde el inicio.',
            ),
            _step(
              '03',
              'Que empiece lo bueno',
              'Un trabajo bien hecho.\nUna nueva conexión.',
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _howItWorks,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Cómo funciona', style: TextStyle(fontSize: 12)),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(23),
        decoration: BoxDecoration(
          color: Palette.ink,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SunMark(size: 39, color: Palette.yellow),
            const SizedBox(height: 17),
            Text(
              '¿Te falta\nun par de manos?',
              style: editorial(26, color: Palette.white),
            ),
            const SizedBox(height: 12),
            const Text(
              'Arreglar, crear, cuidar.\nAlguien por aquí sabe hacerlo.',
              style: TextStyle(
                color: Color(0xFFBDC9B7),
                fontSize: 12,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: publish,
              style: FilledButton.styleFrom(
                backgroundColor: Palette.yellow,
                foregroundColor: Palette.ink,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Publicar mi trabajo', style: TextStyle(fontSize: 12)),
                  SizedBox(width: 8),
                  Icon(Icons.add_rounded, size: 17),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 23),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.handshake_outlined, size: 24, color: Palette.olive),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'La confianza empieza\ncon un buen acuerdo.',
                style: TextStyle(
                  fontSize: 12,
                  color: Palette.muted,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _step(String number, String title, String description) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          number,
          style: editorial(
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
          'Tus próximos comienzos.',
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
              title: 'Esa idea merece unas buenas manos',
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
            title: 'Tu talento tiene un lugar aquí',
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
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Palette.white,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(16),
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
                        'El camino de tu propuesta.',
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
                  onPressed: () => openSheet(
                    context,
                    JobDetails(job: application.job, store: store),
                  ),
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
          'La confianza se acuerda.',
          subtitle: 'El alcance, el tiempo y el monto. Todo en un mismo lugar.',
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
                borderRadius: BorderRadius.circular(16),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => openSheet(
                    context,
                    AgreementSheet(agreement: agreement, store: store),
                  ),
                  borderRadius: BorderRadius.circular(16),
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
                        Text(agreement.job.title, style: editorial(24)),
                        const SizedBox(height: 10),
                        Text(
                          'Con ${agreement.job.owner} · ${agreement.when}',
                          style: const TextStyle(
                            fontSize: 12,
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
          'Buenas ideas para después.',
          subtitle: 'Tus trabajos favoritos y búsquedas, siempre a mano.',
        ),
        const SizedBox(height: 26),
        Text('Búsquedas guardadas', style: editorial(23)),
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
                borderRadius: BorderRadius.circular(16),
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
        Text('Trabajos guardados', style: editorial(23)),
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
                'Lo bueno está cerca.',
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
            const SheetTitle(
              'Encuentra lo que va contigo.',
              eyebrow: 'FILTRAR TRABAJOS',
            ),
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
          'El trabajo nos conecta.',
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
        const SheetTitle('Hay algo bueno por aquí.', eyebrow: 'NOVEDADES'),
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
