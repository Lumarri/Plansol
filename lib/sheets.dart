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
            Text(title, style: heading(25)),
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
                        title: Text('¿Trabajo terminado?', style: heading(25)),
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
                'Trabajo completado',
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
