import 'package:flutter/material.dart';

import '../theme.dart';
import 'api.dart';
import 'components.dart';
import 'job_page.dart';
import 'candidate_pages.dart';
import 'employer_pages.dart';

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Mensajes',
    load: () => model.api.get('messages'),
    builder: (context, data, reload) => ContentPage(
      title: 'Mensajes',
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Actualizar conversaciones',
          icon: const Icon(Icons.refresh),
        ),
      ],
      children: [
        if (records(data['items']).isEmpty)
          const SectionLabel(
            'Aún no tienes conversaciones',
            detail: 'Los empleadores pueden contactarte a partir de una postulación. Aquí encontrarás sus mensajes.',
          ),
        for (final conversation in records(data['items'])) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${conversation['title']}'),
            subtitle: Text(
              '${conversation['own'] == true ? conversation['company'] : conversation['candidate']}${conversation['blocked'] == 1 ? '\nConversación bloqueada' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPage(
              context,
              ConversationPage(
                model: model,
                id: '${conversation['id']}',
                title: '${conversation['title']}',
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ],
    ),
  );
}

class ConversationPage extends StatefulWidget {
  const ConversationPage({
    super.key,
    required this.model,
    required this.id,
    required this.title,
  });
  final EmploymentModel model;
  final String id, title;
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final message = TextEditingController();
  String requestKey = operationId();
  String? pendingBody;
  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Conversación',
    load: () => widget.model.api.get('messages/${widget.id}'),
    builder: (context, data, reload) => ContentPage(
      title: 'Conversación',
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Actualizar mensajes',
          icon: const Icon(Icons.refresh),
        ),
      ],
      bottom: data['blocked'] == 1
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: message,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 3000,
                  decoration: const InputDecoration(
                    labelText: 'Tu mensaje',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                ActionButton(
                  label: 'Enviar mensaje',
                  run: () async {
                    if (message.text.trim().isEmpty) return;
                    if (pendingBody != message.text) {
                      requestKey = operationId();
                      pendingBody = message.text;
                    }
                    await widget.model.api.post('messages/${widget.id}', {
                      'body': message.text,
                      'request_key': requestKey,
                    });
                    message.clear();
                    pendingBody = null;
                    requestKey = operationId();
                    reload();
                  },
                ),
              ],
            ),
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ActionButton(
          secondary: true,
          label: data['muted'] == 1 ? 'Activar avisos' : 'Silenciar avisos',
          run: () async {
            await widget.model.api.put('messages/${widget.id}/mute', {
              'muted': data['muted'] != 1,
            });
            reload();
          },
        ),
        const SizedBox(height: 18),
        if (records(data['items']).isEmpty)
          const Text('Este es el inicio de la conversación.'),
        for (final item in records(data['items'])) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              '${item['sender'] == widget.model.userId ? 'Tú' : item['name']} · ${limaDate(item['created'], time: true)}',
              style: const TextStyle(color: Palette.muted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 5),
          SelectableText('${item['body']}'),
          if (item['sender'] != widget.model.userId)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => openPage(
                  context,
                  ReportPage(
                    model: widget.model,
                    kind: 'message',
                    id: '${item['id']}',
                  ),
                ),
                child: const Text('Reportar mensaje'),
              ),
            ),
          const Divider(),
        ],
        if (data['blocked'] == 1)
          const SectionLabel(
            'Esta conversación está bloqueada',
            detail: 'Puedes consultar el historial, pero no enviar nuevos mensajes.',
          ),
      ],
    ),
  );
}

class InterviewEditor extends StatefulWidget {
  const InterviewEditor({
    super.key,
    required this.model,
    required this.appId,
    this.interview,
  });
  final EmploymentModel model;
  final String appId;
  final Json? interview;
  @override
  State<InterviewEditor> createState() => _InterviewEditorState();
}

class _InterviewEditorState extends State<InterviewEditor> {
  late final place = TextEditingController(
    text: widget.interview?['data']['place'] as String? ?? '',
  );
  late String mode = widget.interview?['data']['mode'] as String? ?? 'onsite';
  DateTime date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay time = const TimeOfDay(hour: 10, minute: 0);
  String duration = '30';
  @override
  void dispose() {
    place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: widget.interview == null
        ? 'Proponer entrevista'
        : 'Proponer nuevo horario',
    bottom: ActionButton(
      label: 'Enviar propuesta de horario',
      run: () async {
        final start = DateTime.utc(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ).add(const Duration(hours: 5));
        await widget.model.api.post(
          'applications/${widget.appId}/interviews${widget.interview == null ? '' : '/${widget.interview!['id']}'}',
          {
            'state': widget.interview == null ? 'proposed' : 'rescheduled',
            'version': widget.interview?['version'],
            'start': start.toIso8601String(),
            'duration': int.parse(duration),
            'mode': mode,
            'place': place.text,
          },
        );
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      const Text(
        'El candidato podrá aceptar, declinar o pedir otro horario. Todas las horas se muestran en Lima (UTC−5).',
      ),
      const SizedBox(height: 20),
      OutlinedButton.icon(
        onPressed: () async {
          final selected = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateTime.now(),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          );
          if (selected != null) setState(() => date = selected);
        },
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text('${date.day}/${date.month}/${date.year}'),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final selected = await showTimePicker(
            context: context,
            initialTime: time,
          );
          if (selected != null) setState(() => time = selected);
        },
        icon: const Icon(Icons.schedule),
        label: Text(
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} · Lima',
        ),
      ),
      const SizedBox(height: 16),
      ChoiceField(
        label: 'Duración',
        value: duration,
        choices: const {
          '15': '15 minutos',
          '30': '30 minutos',
          '45': '45 minutos',
          '60': '60 minutos',
        },
        onChanged: (v) => setState(() => duration = v!),
      ),
      ChoiceField(
        label: 'Modalidad',
        value: mode,
        choices: const {'onsite': 'Presencial', 'remote': 'Videollamada'},
        onChanged: (v) => setState(() => mode = v!),
      ),
      EntryField(
        label: mode == 'remote'
            ? 'Enlace HTTPS de videollamada'
            : 'Dirección y referencia',
        controller: place,
        lines: 2,
        required: true,
        limit: 500,
      ),
    ],
  );
}

class AgreementEditor extends StatefulWidget {
  const AgreementEditor({super.key, required this.model, required this.appId});
  final EmploymentModel model;
  final String appId;
  @override
  State<AgreementEditor> createState() => _AgreementEditorState();
}

class _AgreementEditorState extends State<AgreementEditor> {
  final amount = TextEditingController(),
      scope = TextEditingController(),
      when = TextEditingController();
  @override
  void dispose() {
    for (final c in [amount, scope, when]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Proponer acuerdo',
    bottom: ActionButton(
      label: 'Enviar propuesta de acuerdo',
      run: () async {
        await widget.model.api.post('applications/${widget.appId}/agreement', {
          'state': 'proposed',
          'amount': int.tryParse(amount.text),
          'scope': scope.text,
          'when': when.text,
        });
        if (context.mounted) Navigator.pop(context);
      },
    ),
    children: [
      const Text(
        'Deja claro qué incluye el trabajo. El acuerdo quedará pendiente hasta que la otra persona lo acepte.',
      ),
      const SizedBox(height: 20),
      EntryField(
        label: 'Monto total en soles',
        controller: amount,
        keyboard: TextInputType.number,
        limit: 6,
      ),
      EntryField(
        label: 'Qué incluye y qué entregarás',
        controller: scope,
        lines: 4,
        limit: 1500,
      ),
      EntryField(
        label: 'Fecha y horario acordables',
        controller: when,
        limit: 200,
      ),
    ],
  );
}

class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.model,
    required this.kind,
    required this.id,
  });
  final EmploymentModel model;
  final String kind, id;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final evidence = TextEditingController();
  String reason = 'misleading';
  @override
  void dispose() {
    evidence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Reportar',
    bottom: ActionButton(
      label: 'Enviar reporte',
      run: () async {
        await widget.model.api.post('reports', {
          'target_kind': widget.kind,
          'target_id': widget.id,
          'reason': reason,
          'evidence': evidence.text,
        });
        if (context.mounted) {
          notice(
            context,
            'Reporte registrado. Verás la respuesta en Novedades.',
          );
          Navigator.pop(context);
        }
      },
    ),
    children: [
      const Text(
        'Cuéntanos qué ocurrió. El equipo revisará el contenido y registrará su decisión.',
      ),
      const SizedBox(height: 20),
      ChoiceField(
        label: 'Motivo',
        value: reason,
        choices: reportReasons,
        onChanged: (v) => setState(() => reason = v!),
      ),
      EntryField(
        label: 'Detalles que ayuden a revisar (opcional)',
        controller: evidence,
        lines: 4,
        limit: 2000,
      ),
    ],
  );
}

const reportReasons = {
  'fee': 'Cobro para postular',
  'impersonation': 'Suplantación',
  'offensive': 'Contenido ofensivo',
  'misleading': 'Oferta engañosa',
  'other': 'Otro motivo',
};

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Novedades',
    load: () => model.api.get('notifications'),
    builder: (context, data, reload) => ContentPage(
      title: 'Novedades',
      children: [
        if (records(data['items']).isEmpty)
          const SectionLabel(
            'No tienes novedades',
            detail: 'Aquí aparecerán mensajes, entrevistas, cambios de estado y coincidencias de tus alertas.',
          ),
        for (final item in records(data['items'])) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${item['title']}',
              style: TextStyle(
                fontWeight: item['seen'] == 0
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
            subtitle: Text(limaDate(item['created'], time: true)),
            onTap: () {
              final route = '${item['resource']}'.split('/');
              switch (route.first) {
                case 'job':
                  openPage(context, VacancyPage(model: model, id: route.last));
                case 'application':
                  openPage(
                    context,
                    ApplicationRecordPage(model: model, id: route.last),
                  );
                case 'conversation':
                  openPage(
                    context,
                    ConversationPage(
                      model: model,
                      id: route.last,
                      title: 'Conversación del empleo',
                    ),
                  );
                case 'organization':
                  openPage(context, CompanyPage(model: model, id: route.last));
              }
            },
          ),
          const Divider(height: 1),
        ],
        if (records(data['items']).isNotEmpty)
          ActionButton(
            secondary: true,
            label: 'Marcar como leídas',
            run: () async {
              await model.api.put('notifications', {});
              reload();
            },
          ),
      ],
    ),
  );
}

class ModerationPage extends StatefulWidget {
  const ModerationPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<ModerationPage> createState() => _ModerationPageState();
}

class _ModerationPageState extends State<ModerationPage> {
  String state = 'open';
  @override
  Widget build(BuildContext context) => RemotePage(
    key: ValueKey(state),
    title: 'Moderación',
    load: () => widget.model.api.get('reports', {'state': state}),
    builder: (context, data, reload) => ContentPage(
      title: 'Cola de moderación',
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Actualizar cola',
          icon: const Icon(Icons.refresh),
        ),
      ],
      children: [
        ChoiceField(
          label: 'Estado del reporte',
          value: state,
          choices: const {
            'open': 'Abiertos',
            'assigned': 'Asignados',
            'resolved': 'Resueltos',
          },
          onChanged: (v) => setState(() => state = v!),
        ),
        if (records(data['items']).isEmpty)
          const Text('No hay reportes en este estado.'),
        for (final report in records(data['items']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              reportReasons[report['reason']] ?? '${report['reason']}',
            ),
            subtitle: Text(
              '${report['priority'] == 'high' ? 'Prioridad alta' : 'Prioridad normal'} · ${limaDate(report['created'])}',
            ),
            onTap: () async {
              await openPage(
                context,
                ModerationDecisionPage(model: widget.model, report: report),
              );
              reload();
            },
          ),
        const SectionLabel('Empleadores pendientes'),
        for (final org in records(data['organizations']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${org['name']}'),
            subtitle: Text(
              '${org['district']} · ${stateLabel(org['verification'])}',
            ),
            onTap: () async {
              await openPage(
                context,
                ReviewPage(model: widget.model, item: org, organization: true),
              );
              reload();
            },
          ),
        const SectionLabel('Vacantes en revisión'),
        for (final job in records(data['jobs']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${job['title']}'),
            subtitle: Text('${job['company']}'),
            onTap: () async {
              await openPage(
                context,
                ReviewPage(model: widget.model, item: job, organization: false),
              );
              reload();
            },
          ),
      ],
    ),
  );
}

class ReviewPage extends StatefulWidget {
  const ReviewPage({
    super.key,
    required this.model,
    required this.item,
    required this.organization,
  });
  final EmploymentModel model;
  final Json item;
  final bool organization;
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final reason = TextEditingController();
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> decide(bool approve) async {
    await widget.model.api.post(
      widget.organization ? 'reports/verify' : 'reports/review-job',
      {
        'org_id': widget.item['id'],
        'job_id': widget.item['id'],
        'version': widget.item['version'],
        'revision': widget.item['revision'],
        'state': widget.organization
            ? approve
                  ? 'approved'
                  : 'corrections'
            : approve
            ? 'published'
            : 'draft',
        'reason': reason.text,
      },
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Revisión',
    children: [
      if (widget.organization) ...[
        Text(
          '${widget.item['name']}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text('${widget.item['district']}'),
        OutlinedButton(
          onPressed: () => openPage(
            context,
            CompanyPage(model: widget.model, id: '${widget.item['id']}'),
          ),
          child: const Text('Revisar página pública'),
        ),
      ] else
        VacancyContent(job: widget.item),
      const SectionLabel(
        'Fundamento de la decisión',
        detail: 'Indica qué comprobaste o qué necesita corregirse. Se registra tu cuenta y la fecha.',
      ),
      EntryField(
        label: 'Motivo (mínimo 10 caracteres)',
        controller: reason,
        lines: 4,
        limit: 1000,
      ),
      ActionButton(
        label: widget.organization
            ? 'Aprobar revisión del empleador'
            : 'Aprobar y publicar',
        run: () => decide(true),
      ),
      ActionButton(
        secondary: true,
        label: 'Solicitar correcciones',
        run: () => decide(false),
      ),
    ],
  );
}

class ModerationDecisionPage extends StatefulWidget {
  const ModerationDecisionPage({
    super.key,
    required this.model,
    required this.report,
  });
  final EmploymentModel model;
  final Json report;
  @override
  State<ModerationDecisionPage> createState() => _ModerationDecisionPageState();
}

class _ModerationDecisionPageState extends State<ModerationDecisionPage> {
  final reason = TextEditingController();
  String decision = 'assign';
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Revisar reporte',
    load: () => widget.model.api.get('reports/${widget.report['id']}'),
    builder: (context, data, reload) => ContentPage(
      title: 'Revisar reporte',
      children: [
        SectionLabel(reportReasons[data['reason']] ?? '${data['reason']}'),
        Text('${data['evidence']}'),
        const SectionLabel('Contenido reportado'),
        if (data['target_kind'] == 'job')
          VacancyContent(job: object(data['resource']))
        else if (data['target_kind'] == 'message')
          Text('${data['resource']['body']}')
        else ...[
          Text('${data['resource']['name']}'),
          Text('${data['resource']['district']}'),
          Text('${data['resource']['data']['description'] ?? ''}'),
        ],
        if (data['state'] == 'resolved')
          Text('Decisión registrada: ${data['decision']}')
        else ...[
          const SectionLabel('Resolver con fundamento'),
          ChoiceField(
            label: 'Acción',
            value: decision,
            choices: const {
              'assign': 'Asignarme el reporte',
              'dismiss': 'Descartar reporte',
              'correction': 'Pedir correcciones',
              'hide': 'Ocultar contenido',
              'suspend': 'Suspender recurso',
            },
            onChanged: (v) => setState(() => decision = v!),
          ),
          EntryField(
            label: 'Motivo de la decisión',
            controller: reason,
            lines: 4,
            limit: 1000,
          ),
          ActionButton(
            label: 'Registrar decisión',
            run: () async {
              await widget.model.api.post('reports/${widget.report['id']}', {
                'decision': decision,
                'reason': reason.text,
              });
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ],
    ),
  );
}
