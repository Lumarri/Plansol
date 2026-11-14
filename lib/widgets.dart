import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

class SunMark extends StatelessWidget {
  const SunMark({super.key, this.size = 38, this.color = Palette.clay});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _SunPainter(color)),
  );
}

class _SunPainter extends CustomPainter {
  const _SunPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * .24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * .055
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * size.width * .37,
        center + direction * size.width * (.46 + (i.isEven ? .025 : 0)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => oldDelegate.color != color;
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SunMark(size: small ? 23 : 27),
      const SizedBox(width: 7),
      Text(
        'plansol',
        style: heading(small ? 23 : 27).copyWith(letterSpacing: -1.1),
      ),
    ],
  );
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    required this.initials,
    this.color = Palette.sage,
    this.size = 36,
  });
  final String initials;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: color,
    child: Text(
      initials,
      style: TextStyle(
        color: Palette.ink,
        fontSize: size * .32,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class SmallLabel extends StatelessWidget {
  const SmallLabel(this.text, {super.key, this.color = Palette.muted});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 10,
      color: color,
      fontWeight: FontWeight.w700,
      letterSpacing: .65,
    ),
  );
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color = Palette.sage,
    this.foreground = Palette.olive,
    this.icon,
  });
  final String text;
  final Color color, foreground;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ],
    ),
  );
}

class JobCard extends StatefulWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.saved,
    required this.onOpen,
    required this.onSave,
  });
  final Job job;
  final bool saved;
  final VoidCallback onOpen, onSave;
  @override
  State<JobCard> createState() => _JobCardState();
}

class _JobCardState extends State<JobCard> {
  bool hovered = false;
  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: motionDuration(context),
        decoration: BoxDecoration(
          color: hovered ? Palette.sage : Palette.white,
          border: const Border(bottom: BorderSide(color: Palette.line)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Palette.sage,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          job.category.icon,
                          color: Palette.olive,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job.category.label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Palette.muted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              job.owner,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: widget.onSave,
                        tooltip: widget.saved
                            ? 'Quitar de guardados'
                            : 'Guardar trabajo',
                        visualDensity: VisualDensity.compact,
                        icon: AnimatedSwitcher(
                          duration: motionDuration(context),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(
                                scale: Tween<double>(
                                  begin: .8,
                                  end: 1,
                                ).animate(animation),
                                child: FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                              ),
                          child: Icon(
                            widget.saved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            key: ValueKey(widget.saved),
                            size: 21,
                            color: widget.saved ? Palette.clay : Palette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    job.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      letterSpacing: -.25,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${job.location} · ${job.time}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    job.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Palette.muted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'S/ ${job.amount}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.5,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'por trabajo',
                          style: TextStyle(fontSize: 11, color: Palette.muted),
                        ),
                      ),
                      if (job.urgent)
                        const Pill(
                          'Para hoy',
                          color: Palette.peach,
                          foreground: Palette.clay,
                          icon: Icons.bolt_rounded,
                        )
                      else
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 17,
                          color: Palette.muted,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 36),
    child: Column(
      children: [
        Icon(icon, size: 28, color: Palette.muted),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: heading(21)),
        const SizedBox(height: 9),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Palette.muted, fontSize: 13),
          ),
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: heading(27)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                style: const TextStyle(color: Palette.muted, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

void showToast(BuildContext context, String text) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
