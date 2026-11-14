import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

String shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class ApplicationTracking extends StatelessWidget {
  const ApplicationTracking({
    super.key,
    required this.application,
    required this.store,
  });
  final Application application;
  final PlansolStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final agreement = store.agreementFor(application);
    final stage = store.stageOf(application);
    final events = <(String, String, DateTime?, bool)>[
      (
        'Propuesta enviada',
        'Tu presentación y contacto quedaron adjuntos.',
        application.submittedAt,
        true,
      ),
      if (stage == ApplicationStage.withdrawn)
        (
          'Propuesta retirada',
          'Puedes volver a postular desde el trabajo.',
          application.withdrawnAt,
          true,
        )
      else ...[
        (
          'Acuerdo propuesto',
          'Alcance, monto y fecha por confirmar entre ambas partes.',
          agreement?.createdAt,
          agreement != null,
        ),
        (
          'Acuerdo aceptado',
          'El acuerdo está listo para empezar.',
          agreement?.acceptedAt,
          agreement?.status == AgreementStatus.active ||
              agreement?.status == AgreementStatus.done,
        ),
        (
          'Trabajo completado',
          'El acuerdo se marcó como completado.',
          agreement?.completedAt,
          agreement?.status == AgreementStatus.done,
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(application.job.title, style: editorial(26)),
        const SizedBox(height: 14),
        Pill(
          stage.label,
          color: stage == ApplicationStage.withdrawn
              ? Palette.peach
              : Palette.sage,
        ),
        const SizedBox(height: 24),
        ...events.indexed.map((event) {
          final (title, description, date, reached) = event.$2;
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Icon(
                      reached
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: reached ? Palette.olive : Palette.muted,
                      size: 24,
                    ),
                    if (event.$1 < events.length - 1)
                      Expanded(child: Container(width: 1, color: Palette.line)),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: reached ? Palette.ink : Palette.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          reached ? description : 'Pendiente',
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 12,
                          ),
                        ),
                        if (date != null)
                          Text(
                            shortDate(date),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Palette.olive,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        const Text(
          'El seguimiento cambia con las acciones de tus acuerdos. No indica que otra persona haya leído la propuesta.',
          style: TextStyle(color: Palette.muted, fontSize: 12),
        ),
        if (application.profileName.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SmallLabel('PERFIL ADJUNTO AL POSTULAR'),
          const SizedBox(height: 10),
          Text(
            application.profileName,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (application.profileHeadline.isNotEmpty)
            Text(application.profileHeadline),
          if (application.profileAbout.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(application.profileAbout),
          ],
          if (application.skills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: application.skills.map((skill) => Pill(skill)).toList(),
            ),
          ],
          if (application.profileExperience.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SmallLabel('EXPERIENCIA'),
            const SizedBox(height: 8),
            Text(application.profileExperience),
          ],
          const SizedBox(height: 12),
          const Text(
            'Esta es la versión de tu perfil al enviar la propuesta.',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}
