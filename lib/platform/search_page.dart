import 'dart:async';

import 'package:flutter/material.dart';

import '../location/lima_locations.dart';
import '../theme.dart';
import 'api.dart';
import 'auth_page.dart';
import 'components.dart';
import 'job_page.dart';
import 'candidate_pages.dart';
import 'employer_pages.dart';

class EmploymentSearch extends StatefulWidget {
  const EmploymentSearch({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<EmploymentSearch> createState() => _EmploymentSearchState();
}

class _EmploymentSearchState extends State<EmploymentSearch> {
  final search = TextEditingController();
  final scroll = ScrollController();
  final Map<String, String> filters = {};
  List<Json> jobs = [];
  String? error;
  String cursor = '';
  bool loading = true,
      loadingMore = false,
      catalogEmpty = false,
      failedMore = false;
  int generation = 0;
  Timer? debounce;
  String previousUser = '';
  @override
  void initState() {
    super.initState();
    previousUser = widget.model.userId;
    widget.model.addListener(sessionChanged);
    load();
  }

  Future<void> sessionChanged() async {
    if (previousUser != widget.model.userId) {
      previousUser = widget.model.userId;
      final user = previousUser;
      // Signing in must preserve the query, loaded pages and reading position.
      // Public results do not depend on identity; only refresh saved markers.
      setState(() {
        for (final job in jobs) {
          job['saved'] = false;
        }
      });
      if (!widget.model.signedIn) return;
      try {
        final saved = await widget.model.api.get('saved');
        if (!mounted || widget.model.userId != user) return;
        final ids = records(saved['items']).map((item) => item['id']).toSet();
        setState(() {
          for (final job in jobs) {
            job['saved'] = ids.contains(job['id']);
          }
        });
      } catch (e) {
        if (mounted && widget.model.userId == user) {
          notice(context, 'No pudimos actualizar tus guardados. $e');
        }
      }
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    scroll.dispose();
    widget.model.removeListener(sessionChanged);
    super.dispose();
  }

  Map<String, String> get criteria => {
    ...filters,
    if (search.text.trim().isNotEmpty) 'q': search.text.trim(),
  };
  Future<void> load({bool more = false}) async {
    final request = ++generation;
    setState(() {
      error = null;
      if (more) {
        loadingMore = true;
      } else {
        loading = true;
      }
    });
    try {
      final response = await widget.model.api.get('jobs', {
        ...criteria,
        if (more) 'cursor': cursor,
      });
      if (!mounted || request != generation) return;
      setState(() {
        jobs = more
            ? [...jobs, ...records(response['items'])]
            : records(response['items']);
        cursor = '${response['cursor'] ?? ''}';
        catalogEmpty = response['catalog_empty'] == true;
      });
    } catch (e) {
      if (mounted && request == generation) {
        setState(() {
          error = '$e';
          failedMore = more;
        });
      }
    }
    if (mounted && request == generation) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  Future<void> filter() async {
    final result = await openPage<Map<String, String>>(
      context,
      SearchFilters(initial: filters),
    );
    if (result == null || !mounted) return;
    setState(() {
      filters
        ..clear()
        ..addAll(result);
    });
    load();
  }

  Future<void> open(Json job) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await openPage(
      context,
      VacancyPage(model: widget.model, id: '${job['id']}'),
    );
    if (!mounted) return;
    // Refresh just the visited offer: keep loaded pages, cursor and scroll offset.
    try {
      final fresh = await widget.model.api.get('jobs/${job['id']}');
      if (!mounted) return;
      setState(() {
        final index = jobs.indexWhere((item) => item['id'] == job['id']);
        if (index >= 0) jobs[index] = fresh;
      });
    } catch (e) {
      if (mounted) notice(context, 'No pudimos actualizar esta oferta. $e');
    }
  }

  Future<void> save(Json job) async {
    if (!await requireSession(context, widget.model)) return;
    if (job['saved'] == true) {
      await widget.model.api.delete('jobs/${job['id']}/save');
    } else {
      await widget.model.api.put('jobs/${job['id']}/save', {});
    }
    if (mounted) setState(() => job['saved'] = job['saved'] != true);
  }

  String filterLabel(String key, String value) => switch (key) {
    'type' => employmentTypes[value]!,
    'mode' => employmentModes[value]!,
    'level' => employmentLevels[value]!,
    'period' => 'Sueldo por ${salaryPeriods[value]}',
    'min_salary' => 'Desde S/ $value',
    'days' => 'Últimos $value días',
    'sort' => value == 'recent' ? 'Más recientes' : 'Relevancia',
    _ => value,
  };
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(
      controller: scroll,
      key: const PageStorageKey('employment-search'),
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Encuentra trabajo en Lima',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Para empezar, combinar con tus estudios o seguir creciendo.',
                  style: TextStyle(color: Palette.muted),
                ),
                const SizedBox(height: 22),
                TextField(
                  key: const Key('employment-query'),
                  controller: search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) {
                    debounce?.cancel();
                    load();
                  },
                  onChanged: (_) {
                    debounce?.cancel();
                    debounce = Timer(
                      const Duration(milliseconds: 300),
                      () => load(),
                    );
                  },
                  decoration: InputDecoration(
                    labelText: 'Puesto, habilidad o empleador',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            onPressed: () {
                              search.clear();
                              load();
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: filter,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    filters['district'] ??
                        filters['zone'] ??
                        'Todos los distritos de Lima',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: filter,
                      icon: const Icon(Icons.tune),
                      label: Text(
                        'Filtros${filters.isEmpty ? '' : ' (${filters.length})'}',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        if (!await requireSession(context, widget.model) ||
                            !context.mounted) {
                          return;
                        }
                        await openPage(
                          context,
                          AlertEditor(model: widget.model, criteria: criteria),
                        );
                      },
                      icon: const Icon(Icons.notifications_none),
                      label: const Text('Crear alerta'),
                    ),
                    if (widget.model.signedIn &&
                        ('${widget.model.user?['preferred_type'] ?? ''}'
                                .isNotEmpty ||
                            '${widget.model.user?['preferred_mode'] ?? ''}'
                                .isNotEmpty))
                      TextButton(
                        onPressed: () {
                          final profile = widget.model.user!;
                          filters.clear();
                          if ('${profile['preferred_type'] ?? ''}'.isNotEmpty) {
                            filters['type'] = '${profile['preferred_type']}';
                          }
                          if ('${profile['preferred_mode'] ?? ''}'.isNotEmpty) {
                            filters['mode'] = '${profile['preferred_mode']}';
                          }
                          if ('${profile['district'] ?? ''}'.isNotEmpty) {
                            filters['district'] = '${profile['district']}';
                          }
                          load();
                          notice(
                            context,
                            'Aplicamos tu tipo de empleo, modalidad y distrito preferidos. Puedes quitar cada filtro.',
                          );
                        },
                        child: const Text('Usar mis preferencias'),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final item in const [
                      ('level', 'none', 'Sin experiencia'),
                      ('type', 'part_time', 'Medio tiempo'),
                      ('type', 'internship', 'Prácticas'),
                      ('type', 'gig', 'Puntuales'),
                    ])
                      FilterChip(
                        label: Text(item.$3),
                        selected: filters[item.$1] == item.$2,
                        onSelected: (selected) {
                          if (selected) {
                            filters[item.$1] = item.$2;
                          } else {
                            filters.remove(item.$1);
                          }
                          load();
                        },
                      ),
                  ],
                ),
                if (filters.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final entry in filters.entries.where(
                        (e) => e.key != 'sort',
                      ))
                        TextButton.icon(
                          onPressed: () {
                            filters.remove(entry.key);
                            if (entry.key == 'period') {
                              filters.remove('min_salary');
                            }
                            if (entry.key == 'zone') filters.remove('district');
                            load();
                          },
                          icon: const Icon(Icons.close, size: 16),
                          label: Text(
                            filterLabel(entry.key, entry.value),
                            semanticsLabel:
                                'Quitar filtro ${filterLabel(entry.key, entry.value)}',
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    Text(
                      loading
                          ? 'Buscando…'
                          : '${jobs.length}${cursor.isEmpty ? '' : '+'} ${jobs.length == 1 ? 'empleo' : 'empleos'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Ordenar resultados',
                      onSelected: (value) {
                        filters['sort'] = value;
                        load();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'recent',
                          child: Text('Más recientes'),
                        ),
                        PopupMenuItem(
                          value: 'relevance',
                          child: Text('Relevancia: título primero'),
                        ),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              filters['sort'] == 'relevance'
                                  ? 'Relevancia'
                                  : 'Más recientes',
                            ),
                            const Icon(Icons.unfold_more),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (loading && jobs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  if (error != null && jobs.isEmpty)
                    FailureView(message: error!, retry: load),
                  if (error == null && jobs.isEmpty && catalogEmpty) ...[
                    const SectionLabel(
                      'Todavía no hay empleos publicados',
                      detail: 'Puedes publicar la primera oportunidad de tu comunidad en Lima.',
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (!await requireSession(context, widget.model) ||
                            !context.mounted) {
                          return;
                        }
                        if (widget.model.memberships.isNotEmpty) {
                          widget.model.switchOrganization(
                            '${widget.model.memberships.first['org_id']}',
                          );
                        } else {
                          await openPage(
                            context,
                            CompanyEditor(model: widget.model),
                          );
                        }
                      },
                      child: const Text('Publicar un trabajo'),
                    ),
                  ],
                  if (error == null && jobs.isEmpty && !catalogEmpty) ...[
                    const SectionLabel(
                      'Ningún empleo coincide',
                      detail: 'Prueba otra palabra o quita un filtro. Solo mostramos ofertas abiertas en Lima.',
                    ),
                    OutlinedButton(
                      onPressed: () {
                        search.clear();
                        filters.clear();
                        load();
                      },
                      child: const Text('Limpiar búsqueda y filtros'),
                    ),
                  ],
                  for (final job in jobs) ...[
                    VacancyRow(
                      job: job,
                      onOpen: () => open(job),
                      onSave: () => save(job),
                    ),
                    const Divider(height: 1),
                  ],
                  if (error != null && jobs.isNotEmpty)
                    FailureView(
                      message: failedMore
                          ? 'No pudimos cargar más resultados. $error'
                          : 'No pudimos actualizar. Estos resultados pueden haber cambiado. $error',
                      retry: () => load(more: failedMore),
                    ),
                  if (cursor.isNotEmpty && error == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: OutlinedButton(
                        onPressed: loadingMore || loading
                            ? null
                            : () => load(more: true),
                        child: Text(
                          loadingMore ? 'Cargando…' : 'Ver más empleos',
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class SearchFilters extends StatefulWidget {
  const SearchFilters({super.key, required this.initial});
  final Map<String, String> initial;
  @override
  State<SearchFilters> createState() => _SearchFiltersState();
}

class _SearchFiltersState extends State<SearchFilters> {
  late final Map<String, String> values = Map.of(widget.initial);
  late final minimum = TextEditingController(text: values['min_salary']);
  String? error;
  void change(String key, String? value) => setState(() {
    if (value == null || value.isEmpty) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  });
  @override
  void dispose() {
    minimum.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Filtrar empleos',
    bottom: FilledButton(
      onPressed: () {
        if (minimum.text.isNotEmpty &&
            (int.tryParse(minimum.text) == null ||
                !values.containsKey('period'))) {
          setState(() => error = 'Escribe un monto válido y elige su periodo.');
          return;
        }
        if (minimum.text.isNotEmpty) {
          values['min_salary'] = minimum.text;
        } else {
          values.remove('min_salary');
        }
        Navigator.pop(context, values);
      },
      child: const Text('Ver empleos'),
    ),
    children: [
      const Text(
        'Solo Lima. Las ofertas remotas también están dirigidas a personas de Lima.',
      ),
      const SizedBox(height: 24),
      ChoiceField(
        label: 'Zona de Lima',
        value: values['zone'],
        choices: {for (final zone in LimaZone.values) zone.label: zone.label},
        optional: true,
        onChanged: (v) {
          values.remove('district');
          change('zone', v);
        },
      ),
      ChoiceField(
        label: 'Distrito',
        value: values['district'],
        choices: {
          for (final district in LimaLocations.districts.where(
            (d) => values['zone'] == null || d.zone.label == values['zone'],
          ))
            district.name: district.name,
        },
        optional: true,
        onChanged: (v) => change('district', v),
      ),
      ChoiceField(
        label: 'Tipo de empleo',
        value: values['type'],
        choices: employmentTypes,
        optional: true,
        onChanged: (v) => change('type', v),
      ),
      ChoiceField(
        label: 'Modalidad',
        value: values['mode'],
        choices: employmentModes,
        optional: true,
        onChanged: (v) => change('mode', v),
      ),
      ChoiceField(
        label: 'Experiencia',
        value: values['level'],
        choices: employmentLevels,
        optional: true,
        onChanged: (v) => change('level', v),
      ),
      ChoiceField(
        label: 'Publicado',
        value: values['days'],
        choices: const {
          '1': 'Último día',
          '7': 'Últimos 7 días',
          '30': 'Últimos 30 días',
        },
        optional: true,
        onChanged: (v) => change('days', v),
      ),
      const SectionLabel(
        'Sueldo publicado',
        detail: 'Comparamos soles en el mismo periodo. Al fijar un mínimo, excluimos ofertas sin sueldo informado.',
      ),
      EntryField(
        label: 'Desde S/ (opcional)',
        controller: minimum,
        keyboard: TextInputType.number,
        limit: 6,
      ),
      ChoiceField(
        label: 'Periodo del sueldo',
        value: values['period'],
        choices: salaryPeriods,
        optional: true,
        onChanged: (v) => change('period', v),
      ),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      TextButton(
        onPressed: () {
          minimum.clear();
          setState(values.clear);
        },
        child: const Text('Restablecer filtros'),
      ),
    ],
  );
}
