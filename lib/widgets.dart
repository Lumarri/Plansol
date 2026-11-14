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
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6;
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
      SunMark(size: small ? 32 : 40),
      const SizedBox(width: 9),
      Text(
        'plansol',
        style: editorial(small ? 29 : 34)
            .copyWith(fontWeight: FontWeight.w600, letterSpacing: -1.8),
      ),
      Padding(
        padding: const EdgeInsets.only(left: 3, bottom: 16),
        child: Text(
          '®',
          style: TextStyle(fontSize: small ? 9 : 11, color: Palette.olive),
        ),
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
      letterSpacing: 1.7,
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
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ],
    ),
  );
}

class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key, required this.onExplore});
  final VoidCallback onExplore;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth > 620;
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFE9EDDF),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -45,
              top: -65,
              child: Container(
                width: 290,
                height: 290,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Palette.olive.withValues(alpha: .09),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -10,
              bottom: -120,
              child: Container(
                width: 330,
                height: 330,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Palette.olive.withValues(alpha: .09),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(wide ? 32 : 24),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SmallLabel(
                          'HECHO CERCA. HECHO BIEN.',
                          color: Palette.olive,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Hay talento\na la vuelta.',
                          style: editorial(wide ? 43 : 34),
                        ),
                        const SizedBox(height: 13),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: const Text(
                            'Conecta con buenas manos.\nY pon tus ideas en marcha.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Palette.olive,
                              height: 1.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        InkWell(
                          onTap: onExplore,
                          borderRadius: BorderRadius.circular(5),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Encuentra tu próximo trabajo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (wide)
                    const SizedBox(
                      width: 245,
                      height: 210,
                      child: _CraftIllustration(),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: SunMark(size: 68),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _CraftIllustration extends StatelessWidget {
  const _CraftIllustration();
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned(right: 8, top: 0, child: SunMark(size: 75)),
      Positioned(
        left: 5,
        top: 18,
        child: Transform.rotate(
          angle: -.11,
          child: Container(
            width: 152,
            height: 161,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Palette.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Palette.ink.withValues(alpha: .07),
                  blurRadius: 12,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.handyman_outlined,
                  size: 36,
                  color: Palette.olive,
                ),
                const SizedBox(height: 16),
                Text('Buenas\nmanos.', style: editorial(24)),
                const SizedBox(height: 10),
                Container(height: 3, width: 42, color: Palette.yellow),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        right: 2,
        bottom: 1,
        child: Transform.rotate(
          angle: .09,
          child: Container(
            width: 123,
            height: 123,
            decoration: const BoxDecoration(
              color: Palette.yellow,
              shape: BoxShape.circle,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.handshake_outlined,
                  size: 35,
                  color: Palette.ink,
                ),
                const SizedBox(height: 8),
                Text(
                  'De persona\na persona',
                  textAlign: TextAlign.center,
                  style: editorial(14).copyWith(letterSpacing: -.5),
                ),
              ],
            ),
          ),
        ),
      ),
      const Positioned(
        left: 3,
        bottom: -3,
        child: Icon(Icons.eco_outlined, size: 34, color: Palette.olive),
      ),
    ],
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
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hovered
                ? Palette.olive.withValues(alpha: .45)
                : Palette.line,
          ),
          boxShadow: [
            if (hovered)
              BoxShadow(
                color: Palette.ink.withValues(alpha: .05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onOpen,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          color: job.color,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          job.category.icon,
                          size: 23,
                          color:
                              job.category == Category.creative ||
                                  job.category == Category.moving
                              ? Palette.clay
                              : Palette.olive,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          job.category.label,
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: widget.onSave,
                        tooltip: widget.saved
                            ? 'Quitar de guardados'
                            : 'Guardar trabajo',
                        icon: Icon(
                          widget.saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 21,
                          color: widget.saved ? Palette.clay : Palette.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 51,
                    child: Text(
                      job.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                        letterSpacing: -.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: Palette.muted,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          job.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Palette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('·', style: TextStyle(color: Palette.muted)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          job.time,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Palette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Pill(
                        job.urgent ? 'Para hoy' : 'A coordinar',
                        color: job.urgent ? Palette.peach : Palette.sage,
                        foreground: job.urgent ? Palette.clay : Palette.olive,
                        icon: job.urgent
                            ? Icons.bolt_rounded
                            : Icons.schedule_rounded,
                      ),
                      const Spacer(),
                      Text(
                        'S/ ${job.amount}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.8,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  const Divider(height: 1),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      PersonAvatar(
                        initials: job.initials,
                        color: job.color,
                        size: 25,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        job.owner,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.verified_rounded,
                        size: 13,
                        color: Palette.olive,
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.star_rounded,
                        size: 13,
                        color: Palette.clay,
                      ),
                      const SizedBox(width: 3),
                      Text(job.rating, style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 6),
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
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              color: Palette.sage,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: Palette.olive),
          ),
          const SizedBox(height: 22),
          Text(title, textAlign: TextAlign.center, style: editorial(25)),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Palette.muted),
            ),
          ),
          if (action != null) ...[const SizedBox(height: 22), action!],
        ],
      ),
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
            Text(title, style: editorial(28)),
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
