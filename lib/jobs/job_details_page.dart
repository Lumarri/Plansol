import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets.dart';

/// Returns true when the user chooses to continue in My activity.
class JobDetailsPage extends StatefulWidget {
  const JobDetailsPage({super.key, required this.job, required this.store});
  final Job job;
  final PlansolStore store;

  @override
  State<JobDetailsPage> createState() => _JobDetailsPageState();
}

class _JobDetailsPageState extends State<JobDetailsPage> {
  Future<void> apply() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: RouteSettings(name: '/jobs/${widget.job.id}/apply'),
        builder: (_) => ApplicationPage(job: widget.job, store: widget.store),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final job = widget.job;
      final applied = widget.store.hasApplied(job);
      final draft = widget.store.applicationDraftFor(job) != null;
      final saved = widget.store.savedIds.contains(job.id);
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Volver a trabajos',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text('Trabajo'),
          actions: [
            TextButton.icon(
              onPressed: () => widget.store.toggleSaved(job),
              icon: Icon(
                saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                size: 19,
              ),
              label: Text(saved ? 'Guardado' : 'Guardar'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: const Key('job-details-scroll'),
                padding: const EdgeInsets.all(AppLayout.gutter),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.contentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (applied) ...[
                          const _Notice(
                            text: 'Ya enviaste tu propuesta. Puedes verla en Mi actividad.',
                            success: true,
                          ),
                          const SizedBox(height: AppLayout.section),
                        ],
                        Text(
                          job.category.label,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: Palette.muted),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          job.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppLayout.section),
                        JobSummary(job: job),
                        const SizedBox(height: AppLayout.section),
                        const Divider(height: 1),
                        _DetailSection(
                          title: 'Qué necesitas hacer',
                          text: job.description,
                        ),
                        _DetailSection(
                          title: 'Lugar del trabajo',
                          text:
                              '${job.zone?.label ?? 'Lima'} · ${job.location}',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          job.address.isEmpty
                              ? 'Dirección por coordinar con quien publica.'
                              : job.address,
                        ),
                        _DetailSection(
                          title: 'Materiales y herramientas',
                          text: job.materials,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Row(
                            children: [
                              PersonAvatar(initials: job.initials, size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Publicado por ${job.owner}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      job.time,
                                      style: const TextStyle(
                                        color: Palette.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (job.isMine)
                          const _Notice(
                            text: 'Esta es tu publicación. Las nuevas postulaciones aparecerán en Mi actividad.',
                          ),
                        if (!job.isMine && !applied)
                          const Text(
                            'Puedes proponer otro monto. El trabajo empieza cuando ambas personas aceptan un acuerdo.',
                            style: TextStyle(
                              color: Palette.muted,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!job.isMine)
              JobActionBar(
                child: FilledButton(
                  key: Key(applied ? 'view-application' : 'start-application'),
                  onPressed: applied
                      ? () => Navigator.pop(context, true)
                      : apply,
                  child: Text(
                    applied
                        ? 'Ver mi propuesta'
                        : draft
                        ? 'Continuar propuesta'
                        : 'Postular a este trabajo',
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class JobSummary extends StatelessWidget {
  const JobSummary({super.key, required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'S/ ${job.amount}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const Text(
            'por trabajo · monto conversable',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        '${job.location} · ${job.when}',
        style: const TextStyle(fontSize: 14),
      ),
      const SizedBox(height: 5),
      Text(
        'Tiempo estimado: ${job.duration}',
        style: const TextStyle(fontSize: 13, color: Palette.muted),
      ),
    ],
  );
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.text});
  final String title, text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppLayout.section),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(text, style: const TextStyle(height: 1.6)),
      ],
    ),
  );
}

class JobActionBar extends StatelessWidget {
  const JobActionBar({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      color: Palette.white,
      border: Border(top: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.gutter,
          vertical: 12,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppLayout.contentWidth),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.success = false});
  final String text;
  final bool success;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: success ? Palette.successSurface : Palette.sage,
      borderRadius: BorderRadius.circular(AppLayout.radius),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          success
              ? Icons.check_circle_outline_rounded
              : Icons.info_outline_rounded,
          size: 22,
          color: success ? Palette.success : Palette.olive,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: success ? Palette.success : Palette.ink),
          ),
        ),
      ],
    ),
  );
}

class ApplicationPage extends StatefulWidget {
  const ApplicationPage({super.key, required this.job, required this.store});
  final Job job;
  final PlansolStore store;
  @override
  State<ApplicationPage> createState() => _ApplicationPageState();
}

class _ApplicationPageState extends State<ApplicationPage> {
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  late final draft = widget.store.applicationDraftFor(widget.job);
  late final amount = TextEditingController(
    text: draft?.amount ?? '${widget.job.amount}',
  );
  late final message = TextEditingController(text: draft?.message ?? '');
  late final phone = TextEditingController(
    text: draft?.phone ?? widget.store.profile.phone,
  );
  late final email = TextEditingController(
    text: draft?.email ?? widget.store.profile.email,
  );
  final amountFocus = FocusNode(),
      messageFocus = FocusNode(),
      phoneFocus = FocusNode(),
      emailFocus = FocusNode();
  bool submitting = false, submitted = false;
  String? error;

  @override
  void initState() {
    super.initState();
    for (final controller in [amount, message, phone, email]) {
      controller.addListener(remember);
    }
  }

  void remember() {
    if (submitted) return;
    widget.store.saveApplicationDraft(
      widget.job,
      ApplicationDraft(
        amount: amount.text,
        message: message.text,
        phone: phone.text,
        email: email.text,
      ),
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    for (final controller in [amount, message, phone, email]) {
      controller.removeListener(remember);
      controller.dispose();
    }
    for (final node in [amountFocus, messageFocus, phoneFocus, emailFocus]) {
      node.dispose();
    }
    super.dispose();
  }

  void fail(String message) {
    setState(() {
      submitting = false;
      error = message;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.animateTo(
          0,
          duration: motionDuration(context),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void submit() {
    if (submitting || submitted) return;
    if (!form.currentState!.validate()) {
      final failures = [
        (validateAmount(amount.text), amountFocus),
        (validateApplicationMessage(message.text), messageFocus),
        (validatePhone(phone.text), phoneFocus),
        (validateEmail(email.text), emailFocus),
      ];
      final first = failures.firstWhere((entry) => entry.$1 != null).$2;
      first.requestFocus();
      if (first.context != null) {
        Scrollable.ensureVisible(
          first.context!,
          alignment: .15,
          duration: motionDuration(context),
        );
      }
      return;
    }
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final sent = widget.store.apply(
        widget.job,
        int.parse(amount.text.trim()),
        message.text.trim(),
        phone: phone.text,
        email: email.text,
      );
      if (!sent) {
        fail(
          widget.store.hasApplied(widget.job)
              ? 'Ya tienes una propuesta enviada para este trabajo. Vuelve al detalle para verla.'
              : 'No se pudo guardar tu propuesta. Revisa los datos y vuelve a intentarlo.',
        );
        return;
      }
      submitted = true;
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.pop(context, true);
    } catch (_) {
      fail(
        'No se pudo guardar la propuesta. Lo que escribiste sigue aquí. Inténtalo de nuevo.',
      );
    }
  }

  Future<void> discard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Descartar el borrador?'),
        content: const Text(
          'Se borrará lo que escribiste para esta propuesta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      widget.store.discardApplicationDraft(widget.job);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Volver al trabajo',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: const Text('Tu propuesta'),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Opciones del borrador',
          onSelected: (_) => discard(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'discard', child: Text('Descartar borrador')),
          ],
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('application-scroll'),
            controller: scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppLayout.gutter),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.contentWidth,
                ),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.job.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${widget.job.location} · Presupuesto: S/ ${widget.job.amount}',
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Puedes volver sin perder lo escrito durante esta sesión.',
                        style: TextStyle(color: Palette.muted, fontSize: 12),
                      ),
                      const SizedBox(height: AppLayout.section),
                      if (error != null) ...[
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            error!,
                            style: const TextStyle(color: Palette.error),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        key: const Key('application-amount'),
                        controller: amount,
                        focusNode: amountFocus,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Tu monto propuesto',
                          prefixText: 'S/ ',
                          helperText: 'Monto total por el trabajo.',
                        ),
                        validator: validateAmount,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        key: const Key('application-message'),
                        controller: message,
                        focusNode: messageFocus,
                        minLines: 3,
                        maxLines: 7,
                        maxLength: 600,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Cómo puedes ayudar',
                          alignLabelWithHint: true,
                          hintText:
                              'Tu experiencia, herramientas y disponibilidad.',
                        ),
                        validator: validateApplicationMessage,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Contacto para esta propuesta',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Lo adjuntaremos junto con tu perfil. Puedes cambiarlo antes de enviar.',
                        style: TextStyle(color: Palette.muted, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('application-phone'),
                        controller: phone,
                        focusNode: phoneFocus,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        maxLength: 20,
                        decoration: const InputDecoration(
                          labelText: 'Celular (obligatorio)',
                          hintText: '987 654 321',
                          helperText: 'Celular peruano de 9 dígitos; también acepta +51.',
                          helperMaxLines: 3,
                        ),
                        validator: validatePhone,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('application-email'),
                        controller: email,
                        focusNode: emailFocus,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        enableSuggestions: false,
                        maxLength: 254,
                        decoration: const InputDecoration(
                          labelText: 'Correo (opcional)',
                        ),
                        validator: validateEmail,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Perfil adjunto: ${widget.store.profile.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (widget.store.profile.headline.isNotEmpty)
                        Text(
                          widget.store.profile.headline,
                          style: const TextStyle(color: Palette.muted),
                        ),
                      const SizedBox(height: 16),
                      const Text(
                        'Prueba local: la propuesta se guarda en esta sesión y no se envía a una persona real.',
                        style: TextStyle(fontSize: 12, color: Palette.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        JobActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('send-application'),
                onPressed: submitting ? null : submit,
                child: Text(
                  submitting ? 'Guardando propuesta…' : 'Enviar mi propuesta',
                ),
              ),
              TextButton(
                key: const Key('save-application-draft'),
                onPressed: submitting
                    ? null
                    : () {
                        remember();
                        Navigator.pop(context);
                      },
                child: const Text('Guardar borrador y salir'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
