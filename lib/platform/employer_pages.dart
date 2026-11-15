import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../location/lima_locations.dart';
import '../theme.dart';
import 'api.dart';
import 'auth_page.dart';
import 'components.dart';
import 'job_page.dart';
import 'candidate_pages.dart';
import 'communication_pages.dart';

class EmployerJobsPage extends StatelessWidget {
  const EmployerJobsPage({
    super.key,
    required this.model,
    this.candidates = false,
  });
  final EmploymentModel model;
  final bool candidates;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: candidates ? 'Candidatos' : 'Vacantes',
    load: () => model.api.get('organizations/${model.organization}/jobs'),
    builder: (context, data, reload) => ContentPage(
      title: candidates ? 'Candidatos por vacante' : 'Mis vacantes',
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Actualizar vacantes',
          icon: const Icon(Icons.refresh),
        ),
      ],
      children: [
        if (!candidates) ...[
          FilledButton.icon(
            onPressed: () async {
              await openPage(context, VacancyEditor(model: model));
              reload();
            },
            icon: const Icon(Icons.add),
            label: const Text('Publicar un trabajo'),
          ),
          const SizedBox(height: 20),
        ],
        if (records(data['items']).isEmpty)
          const SectionLabel(
            'Tu primera vacante empieza aquí',
            detail: 'Puedes ofrecer un empleo, una práctica o un trabajo puntual. Completa los pasos y revisa el anuncio antes de publicarlo.',
          ),
        for (final job in records(data['items'])) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${job['title']}'.isEmpty
                  ? 'Borrador sin título'
                  : '${job['title']}',
            ),
            subtitle: Text(
              '${stateLabel(job['state'])} · ${job['applications_count']} postulaciones\n${employmentTypes[job['type']]} · ${job['district']}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await openPage(
                context,
                candidates
                    ? CandidateBoard(model: model, jobId: '${job['id']}')
                    : ManageVacancyPage(model: model, id: '${job['id']}'),
              );
              reload();
            },
          ),
          const Divider(height: 1),
        ],
      ],
    ),
  );
}

class ManageVacancyPage extends StatelessWidget {
  const ManageVacancyPage({super.key, required this.model, required this.id});
  final EmploymentModel model;
  final String id;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Gestionar vacante',
    load: () => model.api.get('jobs/$id', {'manage': '1'}),
    builder: (context, job, reload) => ContentPage(
      title: 'Gestionar vacante',
      children: [
        Text(
          stateLabel(job['state']),
          style: const TextStyle(
            color: Palette.clay,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        VacancyContent(job: job),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () =>
              openPage(context, CandidateBoard(model: model, jobId: id)),
          child: const Text('Revisar candidatos'),
        ),
        if (!['closed', 'removed'].contains(job['state']))
          OutlinedButton(
            onPressed: () async {
              await openPage(context, VacancyEditor(model: model, job: job));
              reload();
            },
            child: const Text('Editar vacante'),
          ),
        for (final state in switch (job['state']) {
          'draft' => [job['verified'] == true ? 'published' : 'in_review'],
          'in_review' => ['draft'],
          'published' => ['paused', 'closed'],
          'paused' => ['published', 'closed'],
          _ => <String>[],
        })
          ActionButton(
            secondary: true,
            label: switch (state) {
              'published' =>
                job['state'] == 'paused'
                    ? 'Reactivar publicación'
                    : 'Publicar vacante',
              'in_review' => 'Enviar a revisión',
              'draft' => 'Volver a borrador',
              'paused' => 'Pausar publicación',
              _ => 'Cerrar vacante',
            },
            run: () async {
              if (await confirm(
                context,
                'Cambiar publicación',
                state == 'closed'
                    ? 'No recibirá nuevas postulaciones. Las candidaturas enviadas conservarán su historial.'
                    : 'El estado de la publicación cambiará al confirmar.',
              )) {
                await model.api.post('jobs/$id/state', {
                  'state': state,
                  'revision': job['revision'],
                });
                reload();
              }
            },
          ),
        ActionButton(
          secondary: true,
          label: 'Duplicar como nuevo borrador',
          run: () async {
            final duplicate = await model.api.post('jobs/$id/duplicate');
            if (context.mounted) {
              await openPage(
                context,
                VacancyEditor(model: model, job: duplicate),
              );
            }
            reload();
          },
        ),
        const SectionLabel(
          'Cómo contamos los resultados',
          detail: 'Postulaciones cuenta expedientes confirmados. La apertura de un sitio externo solo indica interés; no confirma una postulación externa. No mostramos visitas que no medimos.',
        ),
      ],
    ),
  );
}

class CandidateBoard extends StatefulWidget {
  const CandidateBoard({super.key, required this.model, required this.jobId});
  final EmploymentModel model;
  final String jobId;
  @override
  State<CandidateBoard> createState() => _CandidateBoardState();
}

class _CandidateBoardState extends State<CandidateBoard> {
  final search = TextEditingController();
  String stage = '', date = '', answerQuery = '';
  bool shortlisted = false;
  final answer = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Candidatos',
    load: () => widget.model.api.get('jobs/${widget.jobId}/candidates'),
    builder: (context, data, reload) {
      final items = records(data['items'])
          .where(
            (a) =>
                (stage.isEmpty || a['state'] == stage) &&
                (!shortlisted || a['preference']['shortlisted'] == 1) &&
                (search.text.isEmpty ||
                    '${a['data']['profile']['name']}'.toLowerCase().contains(
                      search.text.toLowerCase(),
                    )) &&
                (answerQuery.isEmpty ||
                    object(a['data']['answers']).values.any(
                      (v) => '$v'.toLowerCase().contains(
                        answerQuery.toLowerCase(),
                      ),
                    )) &&
                (date.isEmpty ||
                    (DateTime.tryParse('${a['created']}')?.isAfter(
                          DateTime.now().subtract(
                            Duration(days: int.parse(date)),
                          ),
                        ) ??
                        false)),
          )
          .toList();
      return ContentPage(
        title: 'Candidatos',
        actions: [
          IconButton(
            onPressed: reload,
            tooltip: 'Actualizar candidatos',
            icon: const Icon(Icons.refresh),
          ),
        ],
        children: [
          TextField(
            controller: search,
            decoration: const InputDecoration(
              labelText: 'Buscar por nombre',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          ChoiceField(
            label: 'Etapa',
            value: stage,
            choices: {
              for (final key in [
                'submitted',
                'in_review',
                'interviewing',
                'offer',
                'hired',
                'rejected',
                'withdrawn',
              ])
                key: stateLabel(key),
            },
            optional: true,
            onChanged: (v) => setState(() => stage = v ?? ''),
          ),
          ChoiceField(
            label: 'Fecha de postulación',
            value: date,
            choices: const {
              '1': 'Último día',
              '7': 'Últimos 7 días',
              '30': 'Últimos 30 días',
            },
            optional: true,
            onChanged: (v) => setState(() => date = v ?? ''),
          ),
          TextField(
            controller: answer,
            decoration: const InputDecoration(
              labelText: 'Buscar texto en respuestas',
              helperText: 'Ayuda a revisar; no decide por ti.',
            ),
            onChanged: (v) => setState(() => answerQuery = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Solo mi preselección'),
            value: shortlisted,
            onChanged: (v) => setState(() => shortlisted = v),
          ),
          SectionLabel('${items.length} candidaturas'),
          if (items.isEmpty)
            const Text(
              'No hay candidaturas con estos criterios. Puedes ampliar los filtros.',
            ),
          for (final app in items) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${app['data']['profile']['name']}'),
              subtitle: Text(
                '${app['data']['profile']['headline'] ?? ''}\n${stateLabel(app['state'])} · ${limaDate(app['created'])}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await openPage(
                  context,
                  ApplicationRecordPage(
                    model: widget.model,
                    id: '${app['id']}',
                  ),
                );
                reload();
              },
            ),
            const Divider(height: 1),
          ],
        ],
      );
    },
  );
}

class VacancyEditor extends StatefulWidget {
  const VacancyEditor({super.key, required this.model, this.job});
  final EmploymentModel model;
  final Json? job;
  @override
  State<VacancyEditor> createState() => _VacancyEditorState();
}

class _VacancyEditorState extends State<VacancyEditor> {
  late final fields = {
    for (final key in [
      'title',
      'description',
      'requirements',
      'desirable',
      'benefits',
      'skills',
      'schedule',
      'address',
      'category',
      'external_url',
      'salary_min',
      'salary_max',
    ])
      key: TextEditingController(text: '${widget.job?[key] ?? ''}'),
  };
  late Json values = {
    'type': 'part_time',
    'mode': 'onsite',
    'level': 'none',
    'district': '',
    'period': 'month',
    'method': 'internal',
    'requires_cv': false,
    'deadline': '',
    ...?widget.job,
  };
  late List<Json> questions = records(widget.job?['questions']);
  late String? id = widget.job?['id'] as String?;
  late int revision = widget.job?['revision'] as int? ?? 1;
  final requestKey = operationId();
  final form = GlobalKey<FormState>();
  int step = 0;
  String? error;
  bool busy = false;
  static const steps = [
    'El trabajo',
    'Lugar y horario',
    'Condiciones',
    'Postulación',
    'Revisión',
  ];
  Json get payload => {
    ...values,
    for (final e in fields.entries) e.key: e.value.text,
    'salary_min': fields['salary_min']!.text.isEmpty
        ? null
        : int.tryParse(fields['salary_min']!.text),
    'salary_max': fields['salary_max']!.text.isEmpty
        ? null
        : int.tryParse(fields['salary_max']!.text),
    'questions': questions,
    'org_id': widget.job?['org_id'] ?? widget.model.organization,
    'revision': revision,
    'request_key': requestKey,
  };
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<Json> save() async {
    final saved = id == null
        ? await widget.model.api.post('jobs', payload)
        : await widget.model.api.put('jobs/$id', payload);
    id = '${saved['id']}';
    revision = saved['revision'] as int;
    return saved;
  }

  Future<void> next() async {
    if (busy || !form.currentState!.validate()) return;
    if (step == 1 && '${values['district']}'.isEmpty) {
      setState(() => error = 'Elige un distrito de Lima.');
      return;
    }
    if (step == 2 &&
        ['salary_min', 'salary_max'].any(
          (key) =>
              fields[key]!.text.isNotEmpty &&
              int.tryParse(fields[key]!.text) == null,
        )) {
      setState(() => error = 'Escribe montos enteros en soles.');
      return;
    }
    if (step < 4) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        step++;
        error = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await save();
      if (saved['state'] == 'draft') {
        await widget.model.api.post('jobs/$id/state', {
          'state': saved['verified'] == true ? 'published' : 'in_review',
          'revision': revision,
        });
      }
      if (mounted) {
        notice(
          context,
          saved['state'] == 'draft' && saved['verified'] != true
              ? 'Vacante enviada a revisión. El borrador ya está guardado.'
              : saved['state'] == 'draft'
              ? 'Vacante publicada.'
              : 'Cambios guardados.',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> exit() async {
    if (await confirm(
      context,
      '¿Salir del editor?',
      'Puedes guardar este borrador para terminarlo después.',
      action: 'Guardar y salir',
    )) {
      try {
        await save();
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) notice(context, '$e');
      }
    }
  }

  Widget entry(
    String key,
    String label, {
    int lines = 1,
    bool required = false,
    int limit = 3000,
  }) => EntryField(
    label: label,
    controller: fields[key]!,
    lines: lines,
    required: required,
    limit: limit,
    keyboard: key.startsWith('salary') ? TextInputType.number : null,
  );
  Widget choice(String key, String label, Map<String, String> options) =>
      ChoiceField(
        label: label,
        value: '${values[key]}',
        choices: options,
        onChanged: (v) => setState(() => values[key] = v),
      );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (popped || busy) return;
      if (step > 0) {
        setState(() => step--);
      } else {
        exit();
      }
    },
    child: ContentPage(
      title: 'Publicar un trabajo',
      actions: [
        IconButton(
          onPressed: busy ? null : exit,
          tooltip: 'Guardar y salir',
          icon: const Icon(Icons.close),
        ),
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: busy ? null : next,
            child: Text(
              busy
                  ? 'Guardando…'
                  : step == 4
                  ? 'Confirmar publicación'
                  : 'Continuar',
            ),
          ),
          if (step > 0)
            TextButton(
              onPressed: busy ? null : () => setState(() => step--),
              child: const Text('Volver al paso anterior'),
            ),
        ],
      ),
      children: [
        Text(
          'Paso ${step + 1} de 5 · ${steps[step]}',
          style: const TextStyle(
            color: Palette.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (step + 1) / 5, minHeight: 3),
        const SizedBox(height: 24),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (step) {
              0 => [
                Text(
                  '¿Qué trabajo ofreces?',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 18),
                entry(
                  'title',
                  'Título del puesto o tarea',
                  required: true,
                  limit: 120,
                ),
                choice('type', 'Tipo de trabajo', employmentTypes),
                choice('level', 'Experiencia necesaria', employmentLevels),
                entry('category', 'Área u oficio', limit: 100),
                entry(
                  'description',
                  'Funciones y resultado esperado',
                  lines: 5,
                  required: true,
                  limit: 6000,
                ),
              ],
              1 => [
                Text(
                  'Lugar y horario',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 18),
                choice('district', 'Distrito de Lima', {
                  for (final d in LimaLocations.districts) d.name: d.name,
                }),
                choice('mode', 'Modalidad', employmentModes),
                if (values['mode'] == 'remote')
                  const Text(
                    'Las ofertas remotas de Plansol también están dirigidas a residentes de Lima.',
                  ),
                entry(
                  'address',
                  'Dirección escrita por quien publica',
                  required: values['mode'] != 'remote',
                  lines: 2,
                  limit: 300,
                ),
                entry(
                  'schedule',
                  'Jornada, días y horario',
                  lines: 2,
                  limit: 300,
                ),
                const Text(
                  'Un horario concreto ayuda a quienes estudian o combinan varios trabajos.',
                ),
              ],
              2 => [
                Text(
                  'Condiciones claras',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 18),
                entry('salary_min', 'Sueldo desde S/ (opcional)', limit: 6),
                entry('salary_max', 'Sueldo hasta S/ (opcional)', limit: 6),
                choice('period', 'Periodo del monto', salaryPeriods),
                entry('requirements', 'Requisitos indispensables', lines: 3),
                entry('desirable', 'Lo que se valora (opcional)', lines: 2),
                entry('skills', 'Habilidades', lines: 2, limit: 600),
                entry(
                  'benefits',
                  'Beneficios o condiciones ofrecidas',
                  lines: 3,
                ),
                const Text(
                  'Pide solo lo necesario para hacer el trabajo. Evita requisitos ajenos al puesto.',
                ),
              ],
              3 => [
                Text(
                  'Cómo recibirás postulaciones',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 18),
                choice('method', 'Lugar de postulación', const {
                  'internal': 'Dentro de Plansol',
                  'external': 'Sitio web externo',
                }),
                if (values['method'] == 'external')
                  entry(
                    'external_url',
                    'Enlace HTTPS del anuncio',
                    required: true,
                    limit: 1000,
                  )
                else ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Solicitar CV obligatorio'),
                    subtitle: const Text(
                      'Déjalo opcional para facilitar el primer empleo o los trabajos puntuales.',
                    ),
                    value: values['requires_cv'] == true,
                    onChanged: (v) => setState(() => values['requires_cv'] = v),
                  ),
                  for (final q in questions)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${q['label']}'),
                      subtitle: Text(
                        q['required'] == true
                            ? 'Respuesta obligatoria'
                            : 'Respuesta opcional',
                      ),
                      trailing: IconButton(
                        tooltip: 'Quitar pregunta',
                        onPressed: () => setState(() => questions.remove(q)),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  if (questions.length < 8)
                    OutlinedButton(
                      onPressed: () async {
                        final q = await openPage<Json>(
                          context,
                          const ScreeningQuestionEditor(),
                        );
                        if (q != null) setState(() => questions.add(q));
                      },
                      child: const Text('Añadir pregunta laboral'),
                    ),
                ],
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) {
                      setState(
                        () => values['deadline'] = DateTime.utc(
                          date.year,
                          date.month,
                          date.day,
                          23,
                          59,
                        ).add(const Duration(hours: 5)).toIso8601String(),
                      );
                    }
                  },
                  child: Text(
                    '${values['deadline']}'.isEmpty
                        ? 'Elegir fecha de cierre (opcional)'
                        : 'Cierra ${limaDate(values['deadline'], time: true)}',
                  ),
                ),
                if ('${values['deadline']}'.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => values['deadline'] = ''),
                    child: const Text('Quitar fecha límite'),
                  ),
              ],
              _ => [
                const Text(
                  'Así se verá tu anuncio. Revisa las condiciones antes de publicarlo.',
                ),
                const SizedBox(height: 20),
                VacancyContent(
                  job: {
                    ...payload,
                    'company':
                        widget.model.memberships
                            .where((m) => m['org_id'] == payload['org_id'])
                            .firstOrNull?['name'] ??
                        widget.job?['company'] ??
                        '',
                  },
                ),
                for (final q in questions) ...[
                  SectionLabel('${q['label']}'),
                  Text(
                    q['required'] == true
                        ? 'Respuesta obligatoria'
                        : 'Respuesta opcional',
                  ),
                ],
                const SizedBox(height: 20),
                for (var i = 0; i < 4; i++)
                  TextButton(
                    onPressed: () => setState(() => step = i),
                    child: Text('Editar ${steps[i].toLowerCase()}'),
                  ),
              ],
            },
          ),
        ),
      ],
    ),
  );
}

class ScreeningQuestionEditor extends StatefulWidget {
  const ScreeningQuestionEditor({super.key});
  @override
  State<ScreeningQuestionEditor> createState() =>
      _ScreeningQuestionEditorState();
}

class _ScreeningQuestionEditorState extends State<ScreeningQuestionEditor> {
  final label = TextEditingController(), options = TextEditingController();
  String type = 'short';
  bool required = false;
  @override
  void dispose() {
    label.dispose();
    options.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Pregunta laboral',
    bottom: FilledButton(
      onPressed: () {
        if (label.text.trim().length < 5) {
          notice(context, 'Escribe una pregunta de al menos 5 caracteres.');
          return;
        }
        Navigator.pop(context, {
          'id': operationId(),
          'label': label.text.trim(),
          'type': type,
          'required': required,
          'options': type == 'single'
              ? options.text
                    .split('\n')
                    .map((v) => v.trim())
                    .where((v) => v.isNotEmpty)
                    .toList()
              : <String>[],
        });
      },
      child: const Text('Añadir pregunta'),
    ),
    children: [
      const Text(
        'Pregunta por habilidades o disponibilidad. Evita información personal ajena al trabajo.',
      ),
      const SizedBox(height: 20),
      EntryField(label: 'Pregunta', controller: label, lines: 2, limit: 200),
      ChoiceField(
        label: 'Tipo de respuesta',
        value: type,
        choices: const {
          'short': 'Respuesta corta',
          'yes_no': 'Sí o no',
          'single': 'Una opción',
          'number': 'Número',
        },
        onChanged: (v) => setState(() => type = v!),
      ),
      if (type == 'single')
        EntryField(
          label: 'Opciones: una por línea',
          controller: options,
          lines: 4,
          limit: 800,
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Respuesta obligatoria'),
        value: required,
        onChanged: (v) => setState(() => required = v),
      ),
    ],
  );
}

class CompanyLogo extends StatelessWidget {
  const CompanyLogo({super.key, required this.url, required this.name});
  final String url, name;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Image.network(
        url,
        width: 88,
        height: 88,
        cacheWidth: 264,
        cacheHeight: 264,
        fit: BoxFit.contain,
        semanticLabel: 'Logotipo de $name',
        errorBuilder: (_, error, stack) => const Text('Logotipo no disponible'),
      ),
    ),
  );
}

class CompanyPage extends StatelessWidget {
  const CompanyPage({super.key, required this.model, required this.id});
  final EmploymentModel model;
  final String id;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Empleador',
    load: () => model.api.get('organizations/$id'),
    builder: (context, org, reload) => ContentPage(
      title: 'Empleador',
      children: [
        if ('${org['logo_url'] ?? ''}'.isNotEmpty)
          CompanyLogo(url: '${org['logo_url']}', name: '${org['name']}'),
        Text(
          '${org['name']}',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text('${org['industry'] ?? ''} · ${org['district']}, Lima'),
        if (org['verification'] == 'approved')
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Perfil revisado por moderación',
              style: TextStyle(color: Palette.success),
            ),
          ),
        const SectionLabel('Quién publica'),
        Text('${org['description'] ?? ''}'),
        if ('${org['website'] ?? ''}'.isNotEmpty)
          SelectableText('${org['website']}'),
        ActionButton(
          secondary: true,
          label: org['following'] == true
              ? 'Dejar de seguir'
              : 'Seguir nuevas vacantes',
          run: () async {
            if (!await requireSession(context, model)) return;
            if (org['following'] == true) {
              await model.api.delete('organizations/$id/follow');
            } else {
              await model.api.put('organizations/$id/follow', {});
            }
            reload();
          },
        ),
        const SectionLabel('Vacantes abiertas'),
        if (records(org['jobs']).isEmpty)
          const Text('No tiene vacantes abiertas en este momento.'),
        for (final job in records(org['jobs'])) ...[
          VacancyRow(
            job: job,
            onOpen: () => openPage(
              context,
              VacancyPage(model: model, id: '${job['id']}'),
            ),
          ),
          const Divider(height: 1),
        ],
        TextButton(
          onPressed: () async {
            if (!await requireSession(context, model) || !context.mounted) {
              return;
            }
            await openPage(
              context,
              ReportPage(model: model, kind: 'organization', id: id),
            );
          },
          child: const Text('Reportar empleador'),
        ),
      ],
    ),
  );
}

class CompanyEditor extends StatefulWidget {
  const CompanyEditor({super.key, required this.model, this.company});
  final EmploymentModel model;
  final Json? company;
  @override
  State<CompanyEditor> createState() => _CompanyEditorState();
}

class _CompanyEditorState extends State<CompanyEditor> {
  late final fields = {
    for (final key in [
      'name',
      'description',
      'industry',
      'website',
      'logo_url',
    ])
      key: TextEditingController(text: '${widget.company?[key] ?? ''}'),
  };
  late String district =
      widget.company?['district'] as String? ?? 'Cercado de Lima';
  final requestKey = operationId();
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: widget.company == null
        ? 'Crear espacio de empleador'
        : 'Editar empleador',
    bottom: ActionButton(
      label: 'Guardar espacio',
      run: () async {
        final body = {
          for (final e in fields.entries) e.key: e.value.text,
          'district': district,
          'request_key': requestKey,
          'version': widget.company?['version'],
        };
        final org = widget.company == null
            ? await widget.model.api.post('organizations', body)
            : await widget.model.api.put(
                'organizations/${widget.company!['id']}',
                body,
              );
        await widget.model.refreshSession();
        widget.model.switchOrganization('${org['id']}');
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      const Text(
        'Puedes publicar como negocio, organización o persona que necesita ayuda. Las ofertas deben corresponder a Lima.',
      ),
      const SizedBox(height: 20),
      EntryField(
        label: 'Nombre público del empleador',
        controller: fields['name']!,
        required: true,
        limit: 100,
      ),
      EntryField(
        label: 'Descripción',
        controller: fields['description']!,
        lines: 4,
      ),
      EntryField(
        label: 'Actividad o sector',
        controller: fields['industry']!,
        limit: 100,
      ),
      ChoiceField(
        label: 'Distrito de Lima',
        value: district,
        choices: {for (final d in LimaLocations.districts) d.name: d.name},
        onChanged: (v) => setState(() => district = v!),
      ),
      EntryField(
        label: 'Sitio web HTTPS (opcional)',
        controller: fields['website']!,
        keyboard: TextInputType.url,
      ),
      EntryField(
        label: 'Enlace al logotipo (opcional)',
        controller: fields['logo_url']!,
        keyboard: TextInputType.url,
      ),
      const Text(
        'Usa el enlace HTTPS a una imagen de tu negocio. Borra el enlace para quitarla.',
      ),
      const SizedBox(height: 16),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: fields['logo_url']!,
        builder: (context, value, child) {
          final uri = Uri.tryParse(value.text.trim());
          if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
            return const SizedBox.shrink();
          }
          return CompanyLogo(url: uri.toString(), name: fields['name']!.text);
        },
      ),
      const Text(
        'Mientras se revisa el perfil puedes preparar borradores y enviar ofertas a revisión. El indicador de revisión solo aparece después de una decisión registrada.',
      ),
    ],
  );
}

class CompanyWorkspace extends StatelessWidget {
  const CompanyWorkspace({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Mi espacio',
    load: () => model.api.get('organizations/${model.organization}'),
    builder: (context, org, reload) {
      final member = model.memberships
          .where((m) => m['org_id'] == model.organization)
          .firstOrNull;
      final admin = ['owner', 'admin'].contains(member?['role']);
      return ContentPage(
        title: 'Mi espacio de empleador',
        children: [
          Text(
            '${org['name']}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(stateLabel(org['verification'])),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => openPage(
              context,
              CompanyPage(model: model, id: '${org['id']}'),
            ),
            child: const Text('Ver página pública'),
          ),
          if (admin) ...[
            OutlinedButton(
              onPressed: () async {
                await openPage(
                  context,
                  CompanyEditor(model: model, company: org),
                );
                reload();
              },
              child: const Text('Editar información'),
            ),
            OutlinedButton(
              onPressed: () => openPage(
                context,
                TeamPage(model: model, orgId: '${org['id']}'),
              ),
              child: const Text('Equipo, permisos e invitaciones'),
            ),
          ],
          OutlinedButton(
            onPressed: () =>
                openPage(context, DiscoverProfilesPage(model: model)),
            child: const Text('Perfiles abiertos a oportunidades'),
          ),
          const SizedBox(height: 20),
          TextButton(
            onPressed: () => model.switchOrganization(null),
            child: const Text('Cambiar a mi perfil candidato'),
          ),
        ],
      );
    },
  );
}

class TeamPage extends StatelessWidget {
  const TeamPage({super.key, required this.model, required this.orgId});
  final EmploymentModel model;
  final String orgId;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Equipo',
    load: () async {
      final team = await model.api.get('organizations/$orgId/team');
      final jobs = await model.api.get('organizations/$orgId/jobs');
      return {...team, 'jobs': jobs['items']};
    },
    builder: (context, data, reload) => ContentPage(
      title: 'Equipo y permisos',
      children: [
        const Text(
          'Los reclutadores solo pueden operar las vacantes asignadas. Al revocar un acceso, el servidor bloquea las siguientes operaciones.',
        ),
        const SizedBox(height: 20),
        for (final member in records(data['items']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${member['name']}'),
            subtitle: Text(
              '${member['email']}\n${member['role']} · ${member['active'] == 1 ? 'Activo' : 'Revocado'}',
            ),
            onTap: () async {
              await openPage(
                context,
                MembershipEditor(
                  model: model,
                  orgId: orgId,
                  member: member,
                  jobs: records(data['jobs']),
                ),
              );
              reload();
            },
          ),
        FilledButton(
          onPressed: () =>
              openPage(context, InvitationPage(model: model, orgId: orgId)),
          child: const Text('Invitar a una persona'),
        ),
      ],
    ),
  );
}

class MembershipEditor extends StatefulWidget {
  const MembershipEditor({
    super.key,
    required this.model,
    required this.orgId,
    required this.member,
    required this.jobs,
  });
  final EmploymentModel model;
  final String orgId;
  final Json member;
  final List<Json> jobs;
  @override
  State<MembershipEditor> createState() => _MembershipEditorState();
}

class _MembershipEditorState extends State<MembershipEditor> {
  late String role = '${widget.member['role']}';
  late bool active = widget.member['active'] == 1;
  final Set<String> assigned = {};
  bool editAssignments = false;
  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Permisos de ${widget.member['name']}',
    bottom: ActionButton(
      label: 'Guardar permisos',
      run: () async {
        if (!await confirm(
          context,
          'Actualizar permisos',
          'El nuevo acceso se aplicará inmediatamente.',
        )) {
          return;
        }
        await widget.model.api.put('organizations/${widget.orgId}/team', {
          'user_id': widget.member['user_id'],
          'role': role,
          'active': active,
          if (editAssignments) 'job_ids': assigned.toList(),
        });
        await widget.model.refreshSession();
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      ChoiceField(
        label: 'Permiso',
        value: role,
        choices: const {
          'owner': 'Propietario',
          'admin': 'Administrador',
          'recruiter': 'Reclutador',
        },
        onChanged: (v) => setState(() => role = v!),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Acceso activo'),
        value: active,
        onChanged: (v) => setState(() => active = v),
      ),
      const Text(
        'Siempre debe quedar un propietario activo. Solo un propietario puede transferir ese permiso a otro miembro activo.',
      ),
      if (role == 'recruiter') ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reemplazar vacantes asignadas'),
          subtitle: const Text(
            'Actívalo para seleccionar la nueva lista completa.',
          ),
          value: editAssignments,
          onChanged: (v) => setState(() => editAssignments = v),
        ),
        if (editAssignments)
          for (final job in widget.jobs)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${job['title']}'),
              value: assigned.contains(job['id']),
              onChanged: (v) => setState(() {
                if (v == true) {
                  assigned.add('${job['id']}');
                } else {
                  assigned.remove(job['id']);
                }
              }),
            ),
      ],
    ],
  );
}

class InvitationPage extends StatefulWidget {
  const InvitationPage({super.key, required this.model, required this.orgId});
  final EmploymentModel model;
  final String orgId;
  @override
  State<InvitationPage> createState() => _InvitationPageState();
}

class _InvitationPageState extends State<InvitationPage> {
  final email = TextEditingController();
  String role = 'recruiter';
  String? code;
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Invitar al equipo',
    bottom: ActionButton(
      label: 'Generar invitación',
      run: () async {
        final result = await widget.model.api.post(
          'organizations/${widget.orgId}/invite',
          {'email': email.text, 'role': role},
        );
        if (mounted) setState(() => code = '${result['code']}');
      },
    ),
    children: [
      EntryField(
        label: 'Correo de la persona invitada',
        controller: email,
        keyboard: TextInputType.emailAddress,
        limit: 254,
      ),
      ChoiceField(
        label: 'Permiso inicial',
        value: role,
        choices: const {'recruiter': 'Reclutador', 'admin': 'Administrador'},
        onChanged: (v) => setState(() => role = v!),
      ),
      const Text(
        'La invitación se usa una sola vez, vence en 3 días y solo puede aceptarla el correo indicado.',
      ),
      const SizedBox(height: 20),
      if (code != null) ...[
        const SectionLabel('Código de invitación'),
        SelectableText(code!),
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: code!)),
          child: const Text('Copiar código para compartir'),
        ),
      ],
    ],
  );
}

class DiscoverProfilesPage extends StatelessWidget {
  const DiscoverProfilesPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Perfiles disponibles',
    load: () => model.api.get('profiles', {'org_id': model.organization!}),
    builder: (context, data, reload) => ContentPage(
      title: 'Abiertos a oportunidades',
      children: [
        const Text(
          'Estas personas eligieron compartir su perfil. El contacto y el CV se comparten al postular.',
        ),
        if (records(data['items']).isEmpty)
          const SectionLabel('Aún no hay perfiles visibles'),
        for (final profile in records(data['items'])) ...[
          SectionLabel('${profile['name']}'),
          Text('${profile['headline'] ?? ''}'),
          Text('${profile['district']}'),
          Text('${profile['skills'] ?? ''}'),
          Text('${profile['about'] ?? ''}'),
          const Divider(),
        ],
      ],
    ),
  );
}
