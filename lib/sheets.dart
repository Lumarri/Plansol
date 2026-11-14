import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'validators.dart';
import 'widgets.dart';

Future<T?> openSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Palette.paper,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 660),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: child,
          ),
        ),
      ),
    );

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.title, {super.key, this.eyebrow});
  final String title;
  final String? eyebrow;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eyebrow != null) ...[
              SmallLabel(eyebrow!),
              const SizedBox(height: 8),
            ],
            Text(title, style: editorial(29)),
          ],
        ),
      ),
      IconButton(
        onPressed: () => Navigator.pop(context),
        tooltip: 'Cerrar',
        icon: const Icon(Icons.close_rounded),
      ),
    ],
  );
}

class JobDetails extends StatefulWidget {
  const JobDetails({super.key, required this.job, required this.store});
  final Job job;
  final PlansolStore store;
  @override
  State<JobDetails> createState() => _JobDetailsState();
}

class _JobDetailsState extends State<JobDetails> {
  final form = GlobalKey<FormState>();
  final message = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  late final amount = TextEditingController(text: '${widget.job.amount}');
  bool proposing = false;
  @override
  void initState() {
    super.initState();
    phone.text = widget.store.profile.phone;
    email.text = widget.store.profile.email;
  }

  @override
  void dispose() {
    message.dispose();
    amount.dispose();
    phone.dispose();
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final job = widget.job;
      final applied = widget.store.hasApplied(job);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetTitle(job.title, eyebrow: job.category.label.toUpperCase()),
          const SizedBox(height: 18),
          Row(
            children: [
              PersonAvatar(initials: job.initials, color: job.color, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.owner,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${job.location} · ${job.time}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => widget.store.toggleSaved(job),
                tooltip: widget.store.savedIds.contains(job.id)
                    ? 'Quitar de guardados'
                    : 'Guardar trabajo',
                icon: Icon(
                  widget.store.savedIds.contains(job.id)
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Palette.sage,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SmallLabel('PRESUPUESTO PROPUESTO'),
                      const SizedBox(height: 5),
                      Text('S/ ${job.amount}', style: editorial(34)),
                    ],
                  ),
                ),
                const Pill(
                  'Conversable',
                  color: Palette.white,
                  icon: Icons.handshake_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'La idea es esta',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            job.description,
            style: const TextStyle(color: Palette.muted, height: 1.8),
          ),
          const SizedBox(height: 20),
          _InfoLine(
            Icons.map_outlined,
            'Zona y distrito',
            '${job.zone?.label ?? 'Lima'} · ${job.location}',
          ),
          _InfoLine(
            Icons.location_on_outlined,
            'Dirección del trabajo',
            job.address.isEmpty ? 'A coordinar con quien publica' : job.address,
          ),
          _InfoLine(Icons.calendar_today_outlined, 'Cuándo', job.when),
          _InfoLine(Icons.schedule_outlined, 'Tiempo estimado', job.duration),
          _InfoLine(
            Icons.handyman_outlined,
            'Materiales y herramientas',
            job.materials,
          ),
          const SizedBox(height: 20),
          if (job.isMine)
            const EmptyState(
              icon: Icons.people_outline_rounded,
              title: 'Tu trabajo ya está publicado',
              message: 'Todavía no hay postulaciones. Cuando alguien se interese, podrán definir juntos un acuerdo.',
            )
          else if (applied)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Palette.sage,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    color: Palette.olive,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ya enviaste tu propuesta. Puedes verla en Mi actividad.',
                      style: TextStyle(color: Palette.olive),
                    ),
                  ),
                ],
              ),
            )
          else if (!proposing)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('start-application'),
                onPressed: () => setState(() => proposing = true),
                icon: const Icon(Icons.waving_hand_outlined, size: 18),
                label: const Text('Me interesa este trabajo'),
              ),
            )
          else
            Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hagamos una propuesta', style: editorial(24)),
                  const SizedBox(height: 10),
                  Text(
                    'Se adjuntará tu perfil de ${widget.store.profile.name}. Revisa tu presentación y contacto antes de enviar.',
                    style: const TextStyle(fontSize: 12, color: Palette.olive),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('application-amount'),
                    controller: amount,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tu propuesta en soles',
                      prefixText: 'S/ ',
                    ),
                    validator: validateAmount,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('application-message'),
                    controller: message,
                    maxLines: 3,
                    maxLength: 600,
                    decoration: const InputDecoration(
                      labelText: 'Preséntate y cuéntale cómo puedes ayudar',
                      alignLabelWithHint: true,
                    ),
                    validator: (v) => (v?.trim().length ?? 0) < 15
                        ? 'Cuéntale un poco más (mínimo 15 caracteres).'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('application-phone'),
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono de contacto (obligatorio)',
                      hintText: '987 654 321',
                      prefixIcon: Icon(Icons.phone_outlined),
                      helperText: 'Celular peruano de 9 dígitos; también puedes usar +51.',
                      helperMaxLines: 2,
                    ),
                    validator: validatePhone,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('application-email'),
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: 254,
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico (opcional)',
                      hintText: 'tu@correo.com',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                    validator: validateEmail,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('send-application'),
                      onPressed: () {
                        if (!form.currentState!.validate()) return;
                        final sent = widget.store.apply(
                          job,
                          int.parse(amount.text.trim()),
                          message.text.trim(),
                          phone: phone.text,
                          email: email.text,
                        );
                        if (!sent) return;
                        setState(() => proposing = false);
                        showToast(
                          context,
                          '¡Propuesta enviada! La encontrarás en Mi actividad.',
                        );
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('Enviar mi propuesta'),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (!job.isMine)
            const Center(
              child: Text(
                'Primero conversen. Después, dejen todo en un acuerdo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Palette.muted),
              ),
            ),
        ],
      );
    },
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.label, this.value);
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: Palette.olive),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: Palette.muted),
              ),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ],
    ),
  );
}

class AgreementSheet extends StatelessWidget {
  const AgreementSheet({
    super.key,
    required this.agreement,
    required this.store,
  });
  final Agreement agreement;
  final PlansolStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final status = agreement.status;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetTitle(
            'Las cosas claras,\nel trabajo bien hecho.',
            eyebrow: 'NUESTRO ACUERDO',
          ),
          const SizedBox(height: 20),
          Pill(
            status == AgreementStatus.done
                ? 'Completado'
                : status == AgreementStatus.active
                ? 'En marcha'
                : 'Pendiente de aceptación',
            icon: status == AgreementStatus.done
                ? Icons.check_circle_outline
                : Icons.handshake_outlined,
          ),
          const SizedBox(height: 20),
          Text(
            agreement.job.title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Entre tú y ${agreement.job.owner}',
            style: const TextStyle(color: Palette.muted),
          ),
          const SizedBox(height: 24),
          const SmallLabel('QUÉ VAMOS A HACER'),
          const SizedBox(height: 10),
          Text(agreement.scope, style: const TextStyle(height: 1.8)),
          const SizedBox(height: 16),
          _InfoLine(
            Icons.calendar_today_outlined,
            'Fecha acordada',
            agreement.when,
          ),
          _InfoLine(
            Icons.schedule_rounded,
            'Duración estimada',
            agreement.duration,
          ),
          _InfoLine(
            Icons.payments_outlined,
            'Monto total acordado',
            'S/ ${agreement.amount} · Pago directo al terminar',
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Palette.olive,
                size: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${agreement.job.owner} ${agreement.sentByMe ? 'aún debe aceptar' : 'propuso estas condiciones'}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                status == AgreementStatus.pending
                    ? Icons.radio_button_unchecked
                    : Icons.check_circle_rounded,
                color: status == AgreementStatus.pending
                    ? Palette.muted
                    : Palette.olive,
                size: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  status == AgreementStatus.pending
                      ? (agreement.sentByMe
                            ? 'Ya enviaste tu propuesta de acuerdo'
                            : 'Falta tu aceptación')
                      : 'Aceptaste las condiciones',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          if (status != AgreementStatus.done && !agreement.sentByMe)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('advance-agreement'),
                onPressed: () async {
                  if (status == AgreementStatus.active) {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(
                          '¿Trabajo terminado?',
                          style: editorial(25),
                        ),
                        content: const Text(
                          'Confirma que se completó lo acordado. El acuerdo pasará a tu historial de trabajos terminados.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Todavía no'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Sí, completado'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                  }
                  store.advanceAgreement(agreement);
                },
                icon: Icon(
                  status == AgreementStatus.pending
                      ? Icons.handshake_outlined
                      : Icons.check_rounded,
                  size: 19,
                ),
                label: Text(
                  status == AgreementStatus.pending
                      ? 'Aceptar este acuerdo'
                      : 'Marcar como completado',
                ),
              ),
            )
          else if (status == AgreementStatus.done)
            const Center(
              child: Text(
                '¡Un buen trabajo, un buen acuerdo! ☀',
                style: TextStyle(
                  color: Palette.olive,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            const Text(
              'Tu propuesta está enviada. Se activará cuando la otra persona la acepte.',
              style: TextStyle(color: Palette.muted),
            ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              'Acuerdo de demostración · Esta demo no realiza pagos',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Palette.muted),
            ),
          ),
        ],
      );
    },
  );
}

class ProposeAgreementSheet extends StatefulWidget {
  const ProposeAgreementSheet({
    super.key,
    required this.application,
    required this.store,
  });
  final Application application;
  final PlansolStore store;
  @override
  State<ProposeAgreementSheet> createState() => _ProposeAgreementSheetState();
}

class _ProposeAgreementSheetState extends State<ProposeAgreementSheet> {
  final form = GlobalKey<FormState>();
  late final scope = TextEditingController(
    text: widget.application.job.description,
  );
  late final amount = TextEditingController(
    text: '${widget.application.amount}',
  );
  final when = TextEditingController();
  @override
  void dispose() {
    scope.dispose();
    amount.dispose();
    when.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SheetTitle(
          'Dejémoslo por escrito.',
          eyebrow: 'PROPONER UN ACUERDO',
        ),
        const SizedBox(height: 12),
        Text(
          widget.application.job.title,
          style: const TextStyle(color: Palette.muted),
        ),
        const SizedBox(height: 22),
        TextFormField(
          controller: scope,
          maxLines: 4,
          maxLength: 1200,
          decoration: const InputDecoration(
            labelText: 'Qué incluye el trabajo',
            alignLabelWithHint: true,
          ),
          validator: (v) => (v?.trim().length ?? 0) < 20
              ? 'Describe el alcance (mínimo 20 caracteres).'
              : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: amount,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Monto acordado',
            prefixText: 'S/ ',
          ),
          validator: validateAmount,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: when,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Fecha y horario propuestos',
          ),
          validator: (v) => (v?.trim().length ?? 0) < 5
              ? 'Indica cuándo se haría el trabajo.'
              : null,
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              widget.store.proposeAgreement(
                widget.application.job,
                int.parse(amount.text.trim()),
                scope.text.trim(),
                when.text.trim(),
              );
              Navigator.pop(context, true);
            },
            child: const Text('Enviar propuesta de acuerdo'),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'La otra persona tendrá que aceptar las condiciones para empezar.',
          style: TextStyle(fontSize: 12, color: Palette.muted),
        ),
      ],
    ),
  );
}
