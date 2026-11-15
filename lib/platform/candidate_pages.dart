import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../location/lima_locations.dart';
import '../theme.dart';
import 'api.dart';
import 'components.dart';
import 'job_page.dart';
import 'communication_pages.dart';
import 'search_page.dart';

class MyJobsPage extends StatefulWidget {
  const MyJobsPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<MyJobsPage> createState() => _MyJobsPageState();
}

class _MyJobsPageState extends State<MyJobsPage> {
  String section = 'applications';
  @override
  Widget build(BuildContext context) => RemotePage(
    key: ValueKey('${widget.model.userId}:$section'),
    title: 'Mis empleos',
    load: () async {
      final applications = await widget.model.api.get('applications');
      final saved = await widget.model.api.get('saved');
      return {...applications, 'saved': saved['items']};
    },
    builder: (context, data, reload) {
      final items = records(data['items'])
          .where(
            (a) => section == 'archived'
                ? a['preference']['archived'] == 1
                : a['preference']['archived'] != 1 &&
                      (section != 'interviews' ||
                          records(a['interviews']).any(
                            (i) => [
                              'proposed',
                              'confirmed',
                              'rescheduled',
                              'change_requested',
                            ].contains(i['state']),
                          )),
          )
          .toList();
      return ContentPage(
        title: 'Mis empleos',
        actions: [
          IconButton(
            onPressed: reload,
            tooltip: 'Actualizar mis empleos',
            icon: const Icon(Icons.refresh),
          ),
        ],
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final entry in const {
                'applications': 'Postulaciones',
                'saved': 'Guardados',
                'interviews': 'Entrevistas',
                'archived': 'Archivados',
              }.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: section == entry.key,
                  onSelected: (_) => setState(() => section = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (section == 'saved') ...[
            if (records(data['saved']).isEmpty)
              const SectionLabel(
                'Aún no guardaste empleos',
                detail: 'Usa el marcador de una oferta para encontrarla aquí.',
              ),
            for (final job in records(data['saved'])) ...[
              VacancyRow(
                job: job,
                onOpen: () async {
                  await openPage(
                    context,
                    VacancyPage(model: widget.model, id: '${job['id']}'),
                  );
                  reload();
                },
                onSave: () async {
                  await widget.model.api.delete('jobs/${job['id']}/save');
                  reload();
                },
              ),
              const Divider(height: 1),
            ],
          ] else ...[
            if (items.isEmpty)
              const SectionLabel(
                'Todavía no hay registros aquí',
                detail: 'Las postulaciones confirmadas y sus entrevistas aparecen en esta sección.',
              ),
            for (final app in items) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${app['data']['job']['title']}'),
                subtitle: Text(
                  '${app['data']['company']}\n${stateLabel(app['state'])} · ${limaDate(app['created'])}',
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
            if (section != 'interviews')
              for (final tracked in records(data['external']).where(
                (e) => section == 'archived'
                    ? e['archived'] == 1
                    : e['archived'] != 1,
              )) ...[
                const SectionLabel('Seguimiento externo'),
                Text('${tracked['job']['title']}'),
                Text(stateLabel(tracked['state'])),
                Text('Registrado por ti · ${tracked['job']['company']}'),
                Wrap(
                  spacing: 8,
                  children: [
                    if (tracked['state'] == 'opened')
                      ActionButton(
                        secondary: true,
                        label: 'Marcar como postulado',
                        run: () async {
                          await widget.model.api.post(
                            'jobs/${tracked['job_id']}/external',
                            {'state': 'self_reported_applied'},
                          );
                          reload();
                        },
                      ),
                    if (tracked['state'] == 'self_reported_applied')
                      ActionButton(
                        secondary: true,
                        label: 'Registrar entrevista',
                        run: () async {
                          await widget.model.api.post(
                            'jobs/${tracked['job_id']}/external',
                            {'state': 'self_reported_interview'},
                          );
                          reload();
                        },
                      ),
                    ActionButton(
                      secondary: true,
                      label: tracked['archived'] == 1
                          ? 'Restaurar seguimiento'
                          : 'Archivar',
                      run: () async {
                        await widget.model.api.post(
                          'jobs/${tracked['job_id']}/external',
                          {
                            'state': tracked['archived'] == 1
                                ? 'unarchive'
                                : 'archived',
                          },
                        );
                        reload();
                      },
                    ),
                  ],
                ),
                const Divider(),
              ],
          ],
        ],
      );
    },
  );
}

class ApplicationRecordPage extends StatelessWidget {
  const ApplicationRecordPage({
    super.key,
    required this.model,
    required this.id,
    this.justSent = false,
  });
  final EmploymentModel model;
  final String id;
  final bool justSent;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Postulación',
    load: () => model.api.get('applications/$id'),
    builder: (context, app, reload) {
      final own = app['own'] == true;
      final profile = object(app['data']['profile']);
      final preference = object(app['preference']);
      final stages = switch (app['state']) {
        'submitted' => ['in_review', 'interviewing', 'rejected'],
        'in_review' => ['interviewing', 'offer', 'rejected'],
        'interviewing' => ['offer', 'rejected'],
        'offer' => ['hired', 'rejected'],
        _ => <String>[],
      };
      return ContentPage(
        title: own ? 'Mi postulación' : 'Candidatura',
        actions: [
          IconButton(
            onPressed: reload,
            tooltip: 'Actualizar postulación',
            icon: const Icon(Icons.refresh),
          ),
        ],
        children: [
          if (justSent) ...[
            const Text(
              'Postulación enviada',
              style: TextStyle(
                color: Palette.success,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            '${app['data']['job']['title']}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text('${app['data']['company']}'),
          const SizedBox(height: 16),
          Text(
            stateLabel(app['state']),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          Text('Enviada ${limaDate(app['created'], time: true)}'),
          const SectionLabel('Perfil enviado'),
          Text(
            '${profile['name']}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final key in [
            'headline',
            'about',
            'experience',
            'education',
            'skills',
            'languages',
            'certifications',
            'availability',
            'portfolio',
          ])
            if ('${profile[key] ?? ''}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${profile[key]}'),
              ),
          const SectionLabel('Presentación'),
          Text('${app['data']['message']}'),
          const SectionLabel('Contacto compartido'),
          SelectableText('${app['data']['phone']}'),
          if ('${app['data']['email'] ?? ''}'.isNotEmpty)
            SelectableText('${app['data']['email']}'),
          if (app['resume'] != null)
            ActionButton(
              secondary: true,
              label: 'Descargar ${app['resume']['name']}',
              run: () async {
                final file = await model.api.get(
                  'resumes/${app['resume_id']}',
                  {'application': id},
                );
                await FilePicker.saveFile(
                  fileName: '${file['name']}',
                  bytes: base64Decode('${file['content']}'),
                  mimeType: 'application/pdf',
                );
              },
            ),
          for (final question in records(app['data']['job']['questions'])) ...[
            SectionLabel('${question['label']}'),
            Text(switch (app['data']['answers'][question['id']]) {
              true => 'Sí',
              false => 'No',
              null => 'Sin respuesta',
              final value => '$value',
            }),
          ],
          if (!own) ...[
            const SectionLabel(
              'Revisión del candidato',
              detail: 'La etapa solo cambia al confirmar una acción. Ver este expediente no marca la postulación como revisada.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final stage in stages)
                  ActionButton(
                    secondary: stage != 'in_review',
                    label: stage == 'hired'
                        ? 'Confirmar contratación'
                        : 'Pasar a ${stateLabel(stage).toLowerCase()}',
                    run: () async {
                      if (await confirm(
                        context,
                        '¿${stateLabel(stage)}?',
                        'El candidato verá este cambio en su historial.',
                      )) {
                        await model.api.post('applications/$id/stage', {
                          'state': stage,
                          'version': app['version'],
                          'detail': stateLabel(stage),
                        });
                        reload();
                      }
                    },
                  ),
              ],
            ),
            ActionButton(
              secondary: true,
              label: preference['shortlisted'] == 1
                  ? 'Quitar preselección interna'
                  : 'Preseleccionar para el equipo',
              run: () async {
                await model.api.put('applications/$id/preference', {
                  'shortlisted': preference['shortlisted'] != 1,
                });
                reload();
              },
            ),
            TextButton(
              onPressed: () async {
                await openPage(
                  context,
                  NotePage(
                    model: model,
                    id: id,
                    initial: '${preference['note']}',
                  ),
                );
                reload();
              },
              child: const Text('Editar mi nota interna'),
            ),
            if ('${preference['note']}'.isNotEmpty)
              Text('Tu nota privada: ${preference['note']}'),
          ],
          const SectionLabel('Conversación y entrevistas'),
          if (app['conversation'] != null)
            OutlinedButton(
              onPressed: () => openPage(
                context,
                ConversationPage(
                  model: model,
                  id: '${app['conversation']['id']}',
                  title: '${app['data']['job']['title']}',
                ),
              ),
              child: const Text('Abrir conversación'),
            )
          else if (!own && stages.isNotEmpty)
            ActionButton(
              secondary: true,
              label: 'Contactar al candidato',
              run: () async {
                await model.api.post('applications/$id/contact');
                reload();
              },
            )
          else
            const Text(
              'La conversación estará disponible cuando te contacte el empleador.',
            ),
          if (!own && stages.isNotEmpty)
            OutlinedButton(
              onPressed: () async {
                await openPage(
                  context,
                  InterviewEditor(model: model, appId: id),
                );
                reload();
              },
              child: const Text('Proponer entrevista'),
            ),
          for (final interview in records(app['interviews'])) ...[
            const SizedBox(height: 16),
            Text(
              '${stateLabel(interview['state'])} · ${limaDate(interview['data']['start'], time: true)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              '${interview['data']['duration']} minutos · ${interview['data']['mode'] == 'remote' ? 'Videollamada' : 'Presencial'}',
            ),
            SelectableText('${interview['data']['place']}'),
            if (![
              'cancelled',
              'completed',
              'declined',
            ].contains(interview['state']))
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (own)
                    for (final action in const {
                      'confirmed': 'Aceptar horario',
                      'change_requested': 'Pedir otro horario',
                      'declined': 'Declinar entrevista',
                    }.entries)
                      ActionButton(
                        secondary: true,
                        label: action.value,
                        run: () async {
                          await model.api.post(
                            'applications/$id/interviews/${interview['id']}',
                            {
                              'state': action.key,
                              'version': interview['version'],
                            },
                          );
                          reload();
                        },
                      ),
                  if (!own) ...[
                    OutlinedButton(
                      onPressed: () async {
                        await openPage(
                          context,
                          InterviewEditor(
                            model: model,
                            appId: id,
                            interview: interview,
                          ),
                        );
                        reload();
                      },
                      child: const Text('Reprogramar'),
                    ),
                    for (final action in const {
                      'cancelled': 'Cancelar entrevista',
                      'completed': 'Marcar completada',
                    }.entries)
                      ActionButton(
                        secondary: true,
                        label: action.value,
                        run: () async {
                          if (await confirm(
                            context,
                            action.value,
                            'El cambio quedará en el historial de ambas partes.',
                          )) {
                            await model.api.post(
                              'applications/$id/interviews/${interview['id']}',
                              {
                                'state': action.key,
                                'version': interview['version'],
                              },
                            );
                            reload();
                          }
                        },
                      ),
                  ],
                ],
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Historial de horarios'),
              children: [
                for (final event in records(interview['history']))
                  ListTile(
                    title: Text(stateLabel(event['state'])),
                    subtitle: Text(
                      '${limaDate(event['data']['start'], time: true)}\nActualizado ${limaDate(event['at'], time: true)}',
                    ),
                  ),
              ],
            ),
          ],
          if (app['data']['job']['type'] == 'gig') ...[
            const SectionLabel('Acuerdo del trabajo puntual'),
            if (app['agreement'] == null && stages.isNotEmpty)
              OutlinedButton(
                onPressed: () async {
                  await openPage(
                    context,
                    AgreementEditor(model: model, appId: id),
                  );
                  reload();
                },
                child: const Text('Proponer alcance y monto'),
              ),
            if (app['agreement'] != null) ...[
              Text(
                '${stateLabel(app['agreement']['state'])} · S/ ${app['agreement']['data']['amount']}',
              ),
              Text('${app['agreement']['data']['scope']}'),
              Text('${app['agreement']['data']['when']}'),
              if (app['agreement']['state'] == 'proposed' &&
                      app['agreement']['author'] != model.userId ||
                  app['agreement']['state'] == 'accepted')
                ActionButton(
                  label: app['agreement']['state'] == 'proposed'
                      ? 'Aceptar acuerdo'
                      : 'Completar trabajo',
                  run: () async {
                    if (await confirm(
                      context,
                      'Confirmar acuerdo',
                      'El cambio quedará registrado para ambas personas.',
                    )) {
                      await model.api.post('applications/$id/agreement', {
                        'state': app['agreement']['state'] == 'proposed'
                            ? 'accepted'
                            : 'completed',
                        'version': app['agreement']['version'],
                      });
                      reload();
                    }
                  },
                ),
            ],
          ],
          const SectionLabel('Historial de la postulación'),
          for (final event in records(app['events']))
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                '${stateLabels[event['kind']] ?? event['detail']}\n${limaDate(event['created'], time: true)}',
              ),
            ),
          const Divider(),
          if (own && stages.isNotEmpty)
            ActionButton(
              secondary: true,
              label: 'Retirar postulación',
              run: () async {
                if (await confirm(
                  context,
                  '¿Retirar postulación?',
                  'El empleador verá que la retiraste. El historial se conserva y no podrás postular otra vez a esta misma vacante.',
                  action: 'Retirar',
                )) {
                  await model.api.post('applications/$id/stage', {
                    'state': 'withdrawn',
                    'version': app['version'],
                    'detail': 'Postulación retirada por el candidato',
                  });
                  reload();
                }
              },
            ),
          if (own && app['state'] == 'offer')
            ActionButton(
              secondary: true,
              label: 'Declinar oferta',
              run: () async {
                if (await confirm(
                  context,
                  '¿Declinar la oferta?',
                  'El empleador recibirá tu decisión.',
                )) {
                  await model.api.post('applications/$id/stage', {
                    'state': 'offer_declined',
                    'version': app['version'],
                  });
                  reload();
                }
              },
            ),
          ActionButton(
            secondary: true,
            label: preference['archived'] == 1
                ? 'Restaurar en Mis empleos'
                : 'Archivar seguimiento',
            run: () async {
              await model.api.put('applications/$id/preference', {
                'archived': preference['archived'] != 1,
              });
              reload();
            },
          ),
        ],
      );
    },
  );
}

class NotePage extends StatefulWidget {
  const NotePage({
    super.key,
    required this.model,
    required this.id,
    required this.initial,
  });
  final EmploymentModel model;
  final String id, initial;
  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  late final note = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Mi nota interna',
    bottom: ActionButton(
      label: 'Guardar nota',
      run: () async {
        await widget.model.api.put('applications/${widget.id}/preference', {
          'note': note.text,
        });
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      const Text(
        'Solo tu cuenta puede ver esta nota. No se envía al candidato.',
      ),
      const SizedBox(height: 20),
      EntryField(label: 'Observaciones laborales', controller: note, lines: 5),
    ],
  );
}

class CandidateProfilePage extends StatefulWidget {
  const CandidateProfilePage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<CandidateProfilePage> createState() => _CandidateProfilePageState();
}

class _CandidateProfilePageState extends State<CandidateProfilePage> {
  late final fields = {
    for (final key in [
      'name',
      'headline',
      'about',
      'experience',
      'education',
      'skills',
      'languages',
      'certifications',
      'portfolio',
      'availability',
      'phone',
      'email',
    ])
      key: TextEditingController(text: '${widget.model.user?[key] ?? ''}'),
  };
  late String district =
      '${widget.model.user?['district'] ?? 'Cercado de Lima'}';
  late bool discoverable = widget.model.user?['discoverable'] == true;
  late String preferredType = '${widget.model.user?['preferred_type'] ?? ''}',
      preferredMode = '${widget.model.user?['preferred_mode'] ?? ''}';
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Mi perfil',
    bottom: ActionButton(
      label: 'Guardar perfil',
      run: () async {
        await widget.model.api.put('me', {
          for (final e in fields.entries) e.key: e.value.text,
          'district': district,
          'discoverable': discoverable,
          'preferred_type': preferredType,
          'preferred_mode': preferredMode,
        });
        await widget.model.refreshSession();
        if (context.mounted) {
          notice(
            context,
            'Perfil guardado. Tus postulaciones anteriores conservan la versión enviada.',
          );
          Navigator.pop(context);
        }
      },
    ),
    children: [
      const Text(
        'No hace falta tener experiencia ni estudios superiores para buscar trabajo. Completa lo que te represente.',
      ),
      const SectionLabel('Cómo te presentas'),
      EntryField(
        label: 'Nombre',
        controller: fields['name']!,
        required: true,
        limit: 100,
      ),
      EntryField(
        label: 'Titular: qué haces o qué buscas',
        controller: fields['headline']!,
        limit: 150,
      ),
      EntryField(label: 'Sobre ti', controller: fields['about']!, lines: 3),
      EntryField(
        label: 'Habilidades, separadas por comas',
        controller: fields['skills']!,
        lines: 2,
      ),
      const SectionLabel(
        'Tu recorrido',
        detail: 'Puedes incluir proyectos, voluntariado, trabajos informales o actividades de estudio.',
      ),
      EntryField(
        label: 'Experiencia (opcional)',
        controller: fields['experience']!,
        lines: 3,
      ),
      EntryField(
        label: 'Educación o formación (opcional)',
        controller: fields['education']!,
        lines: 2,
      ),
      EntryField(label: 'Idiomas (opcional)', controller: fields['languages']!),
      EntryField(
        label: 'Cursos y certificaciones (opcional)',
        controller: fields['certifications']!,
        lines: 2,
      ),
      EntryField(
        label: 'Portafolio HTTPS (opcional)',
        controller: fields['portfolio']!,
        keyboard: TextInputType.url,
      ),
      const SectionLabel('Qué trabajo buscas'),
      ChoiceField(
        label: 'Distrito de Lima',
        value: district,
        choices: {for (final d in LimaLocations.districts) d.name: d.name},
        onChanged: (v) => setState(() => district = v ?? district),
      ),
      ChoiceField(
        label: 'Tipo de empleo preferido',
        value: preferredType,
        choices: employmentTypes,
        optional: true,
        onChanged: (v) => setState(() => preferredType = v ?? ''),
      ),
      ChoiceField(
        label: 'Modalidad preferida',
        value: preferredMode,
        choices: employmentModes,
        optional: true,
        onChanged: (v) => setState(() => preferredMode = v ?? ''),
      ),
      EntryField(
        label: 'Disponibilidad y horarios',
        controller: fields['availability']!,
        lines: 2,
      ),
      const SectionLabel(
        'Contacto privado',
        detail: 'Podrás revisar estos datos antes de cada postulación.',
      ),
      EntryField(
        label: 'Celular',
        controller: fields['phone']!,
        keyboard: TextInputType.phone,
        limit: 20,
      ),
      EntryField(
        label: 'Correo de contacto (opcional)',
        controller: fields['email']!,
        keyboard: TextInputType.emailAddress,
        limit: 254,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Permitir que empleadores vean mi perfil'),
        subtitle: const Text(
          'Comparte tu presentación, habilidades y distrito. Tu CV y contacto siguen privados. Puedes desactivarlo cuando quieras.',
        ),
        value: discoverable,
        onChanged: (v) => setState(() => discoverable = v),
      ),
      OutlinedButton(
        onPressed: () =>
            openPage(context, ResumeLibraryPage(model: widget.model)),
        child: const Text('Mi biblioteca de CV'),
      ),
    ],
  );
}

class ResumeLibraryPage extends StatelessWidget {
  const ResumeLibraryPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Mis CV',
    load: () => model.api.get('resumes'),
    builder: (context, data, reload) => ContentPage(
      title: 'Mi biblioteca de CV',
      children: [
        const Text(
          'Tus archivos son privados. Cada postulación conserva el PDF que elegiste al enviarla.',
        ),
        const SizedBox(height: 16),
        if (records(data['items']).isEmpty)
          const SectionLabel(
            'Aún no cargaste un CV',
            detail: 'Puedes postular sin CV cuando la oferta lo permita.',
          ),
        for (final resume in records(data['items']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text('${resume['name']}'),
            subtitle: Text(limaDate(resume['created'])),
            onTap: () async {
              try {
                final file = await model.api.get('resumes/${resume['id']}');
                await FilePicker.saveFile(
                  fileName: '${file['name']}',
                  bytes: base64Decode('${file['content']}'),
                  mimeType: 'application/pdf',
                );
              } catch (e) {
                if (context.mounted) notice(context, '$e');
              }
            },
          ),
        ActionButton(
          label: 'Cargar nueva versión en PDF',
          run: () async {
            await uploadResume(model);
            reload();
          },
        ),
      ],
    ),
  );
}

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Mis alertas',
    load: () => model.api.get('alerts'),
    builder: (context, data, reload) => ContentPage(
      title: 'Mis alertas',
      children: [
        const Text(
          'Las coincidencias aparecen en Novedades. Puedes elegir frecuencia diaria o semanal y pausar cada alerta.',
        ),
        if (records(data['items']).isEmpty)
          const SectionLabel(
            'Crea tu primera alerta',
            detail: 'Aplica filtros en Buscar y toca Crear alerta.',
          ),
        for (final alert in records(data['items'])) ...[
          SectionLabel('${alert['name']}'),
          Text(
            '${alert['frequency'] == 'weekly' ? 'Semanal' : 'Diaria'} · ${alert['paused'] == 1 ? 'Pausada' : 'Activa'}',
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () async {
                  await openPage(
                    context,
                    AlertEditor(
                      model: model,
                      criteria: object(alert['criteria'])
                          .map((k, v) => MapEntry(k, '$v')),
                      alert: alert,
                    ),
                  );
                  reload();
                },
                child: const Text('Editar filtros y frecuencia'),
              ),
              ActionButton(
                secondary: true,
                label: alert['paused'] == 1 ? 'Reanudar' : 'Pausar',
                run: () async {
                  await model.api.put('alerts/${alert['id']}', {
                    'paused': alert['paused'] != 1,
                  });
                  reload();
                },
              ),
              ActionButton(
                secondary: true,
                label: 'Eliminar',
                run: () async {
                  if (await confirm(
                    context,
                    '¿Eliminar alerta?',
                    'Puedes crear otra búsqueda cuando quieras.',
                    action: 'Eliminar',
                  )) {
                    await model.api.delete('alerts/${alert['id']}');
                    reload();
                  }
                },
              ),
            ],
          ),
          const Divider(),
        ],
        ActionButton(
          secondary: true,
          label: 'Comprobar alertas pendientes',
          run: () async {
            final result = await model.api.post('alerts/run');
            if (context.mounted) {
              notice(
                context,
                '${result['generated']} coincidencias nuevas. Se respeta la frecuencia elegida.',
              );
            }
          },
        ),
      ],
    ),
  );
}

class AlertEditor extends StatefulWidget {
  const AlertEditor({
    super.key,
    required this.model,
    required this.criteria,
    this.alert,
  });
  final EmploymentModel model;
  final Map<String, String> criteria;
  final Json? alert;
  @override
  State<AlertEditor> createState() => _AlertEditorState();
}

class _AlertEditorState extends State<AlertEditor> {
  late final name = TextEditingController(
    text: widget.alert?['name'] as String? ?? 'Trabajos para mí en Lima',
  );
  late Map<String, String> criteria = Map.of(widget.criteria);
  late final query = TextEditingController(text: criteria['q'] ?? '');
  late String frequency = widget.alert?['frequency'] as String? ?? 'daily';
  @override
  void dispose() {
    name.dispose();
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: widget.alert == null ? 'Crear alerta' : 'Editar alerta',
    bottom: ActionButton(
      label: 'Guardar alerta',
      run: () async {
        if (query.text.trim().isEmpty) {
          criteria.remove('q');
        } else {
          criteria['q'] = query.text.trim();
        }
        final body = {
          'name': name.text,
          'frequency': frequency,
          'criteria': criteria,
        };
        if (widget.alert == null) {
          await widget.model.api.post('alerts', body);
        } else {
          await widget.model.api.put('alerts/${widget.alert!['id']}', body);
        }
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      EntryField(
        label: 'Nombre de la alerta',
        controller: name,
        required: true,
        limit: 100,
      ),
      ChoiceField(
        label: 'Frecuencia',
        value: frequency,
        choices: const {'daily': 'Diaria', 'weekly': 'Semanal'},
        onChanged: (v) => setState(() => frequency = v!),
      ),
      const Text('Canal disponible: Novedades dentro de Plansol.'),
      const SectionLabel('Búsqueda guardada'),
      EntryField(
        label: 'Puesto, habilidad o empleador',
        controller: query,
        limit: 150,
      ),
      Text(
        criteria.isEmpty
            ? 'Todos los empleos abiertos de Lima'
            : criteria.entries
                  .map(
                    (e) =>
                        '${const {'q': 'Búsqueda', 'district': 'Distrito', 'zone': 'Zona', 'type': 'Tipo', 'mode': 'Modalidad', 'level': 'Experiencia', 'period': 'Periodo', 'min_salary': 'Desde S/', 'days': 'Últimos días', 'sort': 'Orden'}[e.key] ?? e.key}: ${employmentTypes[e.value] ?? employmentModes[e.value] ?? employmentLevels[e.value] ?? salaryPeriods[e.value] ?? const {'recent': 'Más recientes', 'relevance': 'Relevancia'}[e.value] ?? e.value}',
                  )
                  .join('\n'),
      ),
      TextButton(
        onPressed: () async {
          final result = await openPage<Map<String, String>>(
            context,
            SearchFilters(initial: criteria),
          );
          if (result != null && mounted) setState(() => criteria = result);
        },
        child: const Text('Cambiar filtros'),
      ),
    ],
  );
}

Future<void> exportAccount(EmploymentModel model) async {
  final data = await model.api.get('export');
  await FilePicker.saveFile(
    fileName: 'mis-datos-plansol.json',
    bytes: Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
    ),
    mimeType: 'application/json',
  );
}
