import 'dart:convert';

import '../career/worker_profile.dart';
import '../location/lima_locations.dart';
import '../models.dart';

String normalizeSearch(String value) {
  var normalized = value.toLowerCase().trim();
  const accents = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  for (final accent in accents.entries) {
    normalized = normalized.replaceAll(accent.key, accent.value);
  }
  return normalized;
}

List<String> jobMatchReasons(Job job, WorkerProfile profile) {
  final text = normalizeSearch(
    '${job.title} ${job.description} ${job.category.label}',
  );
  return [
    if (profile.specialties.contains(job.category)) 'Tu especialidad',
    if (profile.skills.any((skill) => text.contains(normalizeSearch(skill))))
      'Tus habilidades',
    if (job.location == profile.district) 'En tu distrito',
  ];
}

class JobSearch {
  const JobSearch({
    this.query = '',
    this.category = Category.all,
    this.zone,
    this.district,
    this.minAmount = 0,
    this.maxAmount = 100000,
    this.urgentOnly = false,
    this.excludeApplied = false,
    this.forYou = false,
    this.sort = 'recent',
  });

  final String query, sort;
  final Category category;
  final LimaZone? zone;
  final String? district;
  final int minAmount, maxAmount;
  final bool urgentOnly, excludeApplied, forYou;

  String get signature => jsonEncode([
    normalizeSearch(query),
    category.name,
    zone?.name,
    district,
    minAmount,
    maxAmount,
    urgentOnly,
    excludeApplied,
    forYou,
    sort,
  ]);

  String get label => [
    if (query.trim().isNotEmpty) query.trim(),
    if (category != Category.all) category.label,
    if (district != null) district! else if (zone != null) zone!.label,
    if (forYou) 'Para ti',
    if (urgentOnly) 'Para hoy',
    if (minAmount > 0) 'Desde S/ $minAmount',
    if (maxAmount < 100000) 'Hasta S/ $maxAmount',
    if (excludeApplied) 'Sin postular',
  ].join(' · ');

  List<Job> results(
    List<Job> jobs,
    WorkerProfile profile,
    bool Function(Job) hasApplied,
  ) {
    final words = normalizeSearch(query)
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final matches = jobs.where((job) {
      final text = normalizeSearch(
        '${job.title} ${job.description} ${job.category.label} ${job.location} ${job.zone?.label ?? ''} ${job.owner}',
      );
      return (category == Category.all || job.category == category) &&
          (zone == null || job.zone == zone) &&
          (district == null || job.location == district) &&
          job.amount >= minAmount &&
          job.amount <= maxAmount &&
          (!urgentOnly || job.urgent) &&
          (!excludeApplied || !hasApplied(job)) &&
          (!forYou ||
              (!job.isMine && jobMatchReasons(job, profile).isNotEmpty)) &&
          words.every(text.contains);
    }).toList();
    final order = {for (var i = 0; i < jobs.length; i++) jobs[i].id: i};
    matches.sort((a, b) {
      final comparison = switch (sort) {
        'high' => b.amount.compareTo(a.amount),
        'low' => a.amount.compareTo(b.amount),
        'match' => jobMatchReasons(
          b,
          profile,
        ).length.compareTo(jobMatchReasons(a, profile).length),
        _ => 0,
      };
      return comparison != 0
          ? comparison
          : order[a.id]!.compareTo(order[b.id]!);
    });
    return matches;
  }
}

class SavedJobSearch {
  const SavedJobSearch({required this.id, required this.criteria});
  final String id;
  final JobSearch criteria;
  String get label =>
      criteria.label.isEmpty ? 'Todos los trabajos' : criteria.label;
}
