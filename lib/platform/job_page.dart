import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../validators.dart';
import 'api.dart';
import 'auth_page.dart';
import 'components.dart';
import 'candidate_pages.dart';
import 'communication_pages.dart';
import 'employer_pages.dart';

Future<Json?> uploadResume(EmploymentModel model) async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf'],
  );
  if (files.isEmpty) return null;
  final file = files.single;
  final length = await file.length();
  if (length == null || length > 3 * 1024 * 1024) {
    throw const ApiFailure('Elige un PDF de hasta 3 MB.');
  }
  final bytes = await file.readAsBytes();
  return model.api.post('resumes', {
    'name': file.name,
    'content': base64Encode(bytes),
  });
}

class VacancyContent extends StatelessWidget {
  const VacancyContent({super.key, required this.job});
  final Json job;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('${job['title']}', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 10),
      Text(
        '${job['company'] ?? ''}',
        style: const TextStyle(fontSize: 16, color: Palette.muted),
      ),
      const SizedBox(height: 20),
      Text(salary(job), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      Text('${job['district']} · ${employmentModes[job['mode']] ?? ''}'),
      const SizedBox(height: 7),
      Text(
        '${employmentTypes[job['type']] ?? ''} · ${employmentLevels[job['level']] ?? ''}',
      ),
      if ('${job['schedule'] ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: 7),
        Text('${job['schedule']}'),
      ],
      if (job['mode'] == 'remote')
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Esta oferta remota requiere residir en Lima.'),
        ),
      for (final section in const {
        'description': 'Qué harás',
        'requirements': 'Requisitos indispensables',
        'desirable': 'Se valora',
        'benefits': 'Qué ofrece',
        'address': 'Dirección del trabajo',
      }.entries)
        if ('${job[section.key] ?? ''}'.isNotEmpty) ...[
          SectionLabel(section.value),
          Text('${job[section.key]}'),
        ],
      const SizedBox(height: 22),
      Text(
        job['requires_cv'] == true
            ? 'Esta oferta solicita CV.'
            : 'Puedes postular con tu perfil. El CV es opcional.',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      if ('${job['deadline'] ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Cierre: ${limaDate(job['deadline'], time: true)}'),
      ],
      if (job['created'] != null) ...[
        const SizedBox(height: 8),
        Text(
          'Publicado ${limaDate(job['created'])}',
          style: const TextStyle(color: Palette.muted),
        ),
      ],
    ],
  );
}

class VacancyPage extends StatelessWidget {
  const VacancyPage({super.key, required this.model, required this.id});
  final EmploymentModel model;
  final String id;
  @override
  Widget build(BuildContext context) => RemotePage(
    title: 'Empleo en Lima',
    load: () => model.api.get('jobs/$id'),
    builder: (context, job, reload) => ContentPage(
      title: 'Empleo en Lima',
      actions: [
        IconButton(
          tooltip: 'Copiar enlace del empleo',
          icon: const Icon(Icons.ios_share),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: 'plansol://app/jobs/$id'));
            notice(context, 'Enlace copiado. Se abre con Plansol instalado.');
          },
        ),
      ],
      bottom: job['application'] != null
          ? FilledButton(
              onPressed: () => openPage(
                context,
                ApplicationRecordPage(
                  model: model,
                  id: '${job['application']['id']}',
                ),
              ),
              child: const Text('Ver mi postulación'),
            )
          : job['accepting'] != true
          ? null
          : ActionButton(
              label: job['method'] == 'external'
                  ? 'Postular en sitio externo'
                  : job['draft'] == true || model.drafts.containsKey(id)
                  ? 'Continuar postulación'
                  : 'Postular',
              run: () async {
                if (!await requireSession(context, model) || !context.mounted) {
                  return;
                }
                if (job['method'] == 'external') {
                  final domain = Uri.parse('${job['external_url']}').host;
                  if (!await confirm(
                    context,
                    'Continuar en $domain',
                    'La postulación se completa en ese sitio. Al regresar puedes registrar tu seguimiento.',
                    action: 'Abrir sitio',
                  )) {
                    return;
                  }
                  final result = await model.api.post('jobs/$id/external', {
                    'state': 'opened',
                  });
                  if (!await launchUrl(
                    Uri.parse('${result['url']}'),
                    mode: LaunchMode.externalApplication,
                  )) {
                    throw const ApiFailure(
                      'No se pudo abrir el navegador. Puedes volver a intentar.',
                    );
                  }
                  if (context.mounted) {
                    if (await confirm(
                      context,
                      'Registrar tu seguimiento',
                      'Cuando termines en el sitio externo, puedes marcar la oferta como postulada. Solo tú registras este estado.',
                      action: 'Marcar como postulado',
                    )) {
                      await model.api.post('jobs/$id/external', {
                        'state': 'self_reported_applied',
                      });
                    }
                  }
                } else {
                  await openPage(
                    context,
                    RemotePage(
                      title: 'Tu postulación',
                      load: () async {
                        final fresh = await model.api.get('jobs/$id');
                        final draft = await model.api.get('jobs/$id/draft');
                        final resumes = await model.api.get('resumes');
                        return {
                          'job': fresh,
                          'draft': model.drafts[id] ?? draft,
                          'resumes': resumes['items'],
                        };
                      },
                      builder: (_, data, _) => InternalApplicationPage(
                        model: model,
                        job: object(data['job']),
                        draft: object(data['draft']),
                        resumes: records(data['resumes']),
                      ),
                    ),
                  );
                }
                reload();
              },
            ),
      children: [
        if (job['accepting'] != true) ...[
          const SectionLabel(
            'Esta vacante ya no recibe postulaciones',
            detail:
                'Puedes conservar el seguimiento y buscar otras oportunidades.',
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver a buscar'),
          ),
          const Divider(),
        ],
        VacancyContent(job: job),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => openPage(
            context,
            CompanyPage(model: model, id: '${job['org_id']}'),
          ),
          child: const Text('Conocer al empleador'),
        ),
        ActionButton(
          secondary: true,
          label: job['saved'] == true
              ? 'Quitar de guardados'
              : 'Guardar empleo',
          run: () async {
            if (!await requireSession(context, model)) return;
            if (job['saved'] == true) {
              await model.api.delete('jobs/$id/save');
            } else {
              await model.api.put('jobs/$id/save', {});
            }
            reload();
          },
        ),
        TextButton(
          onPressed: () async {
            if (!await requireSession(context, model) || !context.mounted) {
              return;
            }
            await openPage(
              context,
              ReportPage(model: model, kind: 'job', id: id),
            );
          },
          child: const Text('Reportar este anuncio'),
        ),
      ],
    ),
  );
}

class InternalApplicationPage extends StatefulWidget {
  const InternalApplicationPage({
    super.key,
    required this.model,
    required this.job,
    this.draft = const {},
    this.resumes = const [],
  });
  final EmploymentModel model;
  final Json job, draft;
  final List<Json> resumes;
  @override
  State<InternalApplicationPage> createState() =>
      _InternalApplicationPageState();
}

class _InternalApplicationPageState extends State<InternalApplicationPage> {
  final form = GlobalKey<FormState>();
  late Json job = widget.job;
  late List<Json> resumes = List.of(widget.resumes);
  late String requestKey =
      widget.draft['request_key'] as String? ?? operationId();
  late String? resumeId = widget.draft['resume_id'] as String?;
  late final message = TextEditingController(
    text: widget.draft['message'] as String? ?? '',
  );
  late final phone = TextEditingController(
    text:
        widget.draft['phone'] as String? ??
        widget.model.user?['phone'] as String? ??
        '',
  );
  late final email = TextEditingController(
    text:
        widget.draft['email'] as String? ??
        widget.model.user?['email'] as String? ??
        '',
  );
  late final Json answers = object(widget.draft['answers']);
  bool review = false, sent = false, discarding = false, busy = false;
  String? error;
  Json errors = {};
  String get id => '${job['id']}';
  Json get payload => {
    'revision': job['revision'],
    'request_key': requestKey,
    'message': message.text,
    'phone': phone.text,
    'email': email.text,
    'resume_id': resumeId,
    'answers': answers,
  };
  @override
  void initState() {
    super.initState();
    for (final c in [message, phone, email]) {
      c.addListener(remember);
    }
  }

  void remember() {
    if (!sent && !discarding) widget.model.remember(id, payload);
  }

  @override
  void dispose() {
    if (!sent && !discarding) {
      remember();
      widget.model.flushDrafts();
    }
    for (final c in [message, phone, email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    remember();
    await widget.model.flushDrafts();
    await widget.model.api.put('jobs/$id/draft', payload);
    if (mounted) {
      notice(context, 'Borrador guardado. Puedes retomarlo desde esta oferta.');
      Navigator.pop(context);
    }
  }

  Future<void> send() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      Json result;
      try {
        result = await widget.model.api.post('jobs/$id/apply', payload);
      } on ApiFailure catch (failure) {
        if (failure.code != 'network') rethrow;
        // A timeout may happen after the transaction committed. Check before reporting failure.
        final current = await widget.model.api.get('jobs/$id');
        if (current['application'] == null) rethrow;
        result = object(current['application']);
      }
      sent = true;
      await widget.model.clearDraft(id);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ApplicationRecordPage(
            model: widget.model,
            id: '${result['id']}',
            justSent: true,
          ),
        ),
      );
    } on ApiFailure catch (failure) {
      if (failure.code == 'revision_changed') {
        try {
          job = await widget.model.api.get('jobs/$id');
        } catch (_) {}
        review = false;
      }
      if (mounted) {
        setState(() {
          error = failure.message;
          errors = failure.fields;
          review = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !review && !busy,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && review && !busy) setState(() => review = false);
    },
    child: ContentPage(
      title: review ? 'Revisa antes de enviar' : 'Tu postulación',
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Opciones del borrador',
          onSelected: (_) async {
            if (busy) return;
            if (await confirm(
              context,
              '¿Descartar borrador?',
              'Se eliminarán las respuestas guardadas para este empleo.',
              action: 'Descartar',
            )) {
              try {
                await widget.model.api.delete('jobs/$id/draft');
                await widget.model.clearDraft(id);
                discarding = true;
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) notice(context, '$e');
              }
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'discard', child: Text('Descartar borrador')),
          ],
        ),
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: busy
                ? null
                : review
                ? send
                : () {
                    if (!form.currentState!.validate()) return;
                    if (message.text.trim().length < 15) {
                      setState(
                        () => error = 'Cuéntanos un poco más: escribe al menos 15 caracteres.',
                      );
                      return;
                    }
                    if (job['requires_cv'] == true &&
                        (resumeId == null || resumeId!.isEmpty)) {
                      setState(
                        () => error = 'Elige el CV que solicita esta oferta.',
                      );
                      return;
                    }
                    remember();
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() {
                      review = true;
                      error = null;
                    });
                  },
            child: Text(
              busy
                  ? 'Enviando…'
                  : review
                  ? 'Enviar postulación'
                  : 'Revisar postulación',
            ),
          ),
          if (!review)
            ActionButton(
              secondary: true,
              label: 'Guardar borrador y salir',
              run: save,
            ),
        ],
      ),
      children: [
        Text('${job['title']}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('${job['company']} · ${job['district']}'),
        const SizedBox(height: 20),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        if (review) ...[
          const Text(
            'El empleador recibirá los siguientes datos. Tu correo de acceso no se adjunta automáticamente.',
          ),
          SectionLabel('${widget.model.user?['name'] ?? ''}'),
          Text('${widget.model.user?['headline'] ?? ''}'),
          const SectionLabel('Presentación'),
          Text(message.text),
          const SectionLabel('Contacto'),
          Text(phone.text),
          if (email.text.isNotEmpty) Text(email.text),
          const SectionLabel('CV'),
          Text(
            resumes.where((r) => r['id'] == resumeId).firstOrNull?['name']
                    as String? ??
                'Sin CV adjunto',
          ),
          if ([
            'experience',
            'education',
            'skills',
            'languages',
            'certifications',
            'portfolio',
            'availability',
          ].any((key) => '${widget.model.user?[key] ?? ''}'.isNotEmpty))
            const SectionLabel('Perfil enviado'),
          for (final key in [
            'experience',
            'education',
            'skills',
            'languages',
            'certifications',
            'portfolio',
            'availability',
          ])
            if ('${widget.model.user?[key] ?? ''}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${widget.model.user?[key]}'),
              ),
          for (final question in records(job['questions'])) ...[
            SectionLabel('${question['label']}'),
            Text(switch (answers[question['id']]) {
              true => 'Sí',
              false => 'No',
              null => 'Sin respuesta',
              final value => '$value',
            }),
          ],
          TextButton(
            onPressed: () => setState(() => review = false),
            child: const Text('Editar respuestas'),
          ),
        ] else
          Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Tu experiencia puede venir de tus estudios, actividades personales o trabajos anteriores. No necesitas completar todo el perfil.',
                ),
                const SizedBox(height: 20),
                EntryField(
                  label: 'Cómo puedes ayudar',
                  controller: message,
                  lines: 3,
                  required: true,
                  error: errors['message'] as String?,
                ),
                TextFormField(
                  key: const Key('platform-phone'),
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Celular (obligatorio)',
                    errorText: errors['phone'] as String?,
                  ),
                  validator: validatePhone,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo de contacto (opcional)',
                  ),
                  validator: validateEmail,
                ),
                SectionLabel(
                  job['requires_cv'] == true
                      ? 'CV obligatorio para esta oferta'
                      : 'CV opcional',
                  detail: 'PDF de hasta 3 MB. El empleador verá la versión que envíes.',
                ),
                ChoiceField(
                  label: 'CV que compartirás',
                  value: resumeId,
                  choices: {
                    for (final resume in resumes)
                      '${resume['id']}': '${resume['name']}',
                  },
                  optional: job['requires_cv'] != true,
                  onChanged: (value) {
                    setState(() => resumeId = value == '' ? null : value);
                    remember();
                  },
                ),
                ActionButton(
                  secondary: true,
                  label: 'Cargar un PDF',
                  run: () async {
                    final resume = await uploadResume(widget.model);
                    if (resume != null && mounted) {
                      setState(() {
                        resumes.add(resume);
                        resumeId = '${resume['id']}';
                      });
                      remember();
                    }
                  },
                ),
                if (records(job['questions']).isNotEmpty)
                  const SectionLabel(
                    'Preguntas del empleador',
                    detail: 'Las respuestas serán evaluadas por una persona. No descartan automáticamente tu postulación.',
                  ),
                for (final question in records(job['questions']))
                  _question(question),
              ],
            ),
          ),
      ],
    ),
  );
  Widget _question(Json q) {
    final key = '${q['id']}';
    final label =
        '${q['label']}${q['required'] == true ? ' (obligatoria)' : ' (opcional)'}';
    void answer(dynamic value) {
      answers[key] = value;
      remember();
    }

    if (q['type'] == 'yes_no' || q['type'] == 'single') {
      return ChoiceField(
        label: label,
        value: answers[key]?.toString(),
        choices: q['type'] == 'yes_no'
            ? const {'true': 'Sí', 'false': 'No'}
            : {for (final option in q['options']) '$option': '$option'},
        optional: q['required'] != true,
        onChanged: (v) {
          setState(
            () => answer(
              q['type'] == 'yes_no'
                  ? v == null || v.isEmpty
                        ? null
                        : v == 'true'
                  : v,
            ),
          );
        },
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        key: ValueKey(key),
        initialValue: answers[key]?.toString(),
        decoration: InputDecoration(labelText: label),
        maxLines: q['type'] == 'number' ? 1 : 3,
        keyboardType: q['type'] == 'number'
            ? TextInputType.number
            : TextInputType.multiline,
        onChanged: (value) =>
            answer(q['type'] == 'number' ? num.tryParse(value) : value),
        validator: (v) => q['required'] == true && (v ?? '').trim().isEmpty
            ? 'Responde esta pregunta.'
            : null,
      ),
    );
  }
}
