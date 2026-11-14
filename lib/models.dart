import 'package:flutter/material.dart';

import 'location/lima_locations.dart';

enum Category {
  all('Todos', Icons.grid_view_rounded),
  home('Hogar', Icons.cottage_outlined),
  repairs('Reparaciones', Icons.handyman_outlined),
  garden('Jardinería', Icons.yard_outlined),
  moving('Mudanzas', Icons.local_shipping_outlined),
  creative('Creativos', Icons.brush_outlined),
  care('Cuidados', Icons.favorite_border_rounded);

  const Category(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Job {
  const Job({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.amount,
    required this.location,
    required this.owner,
    required this.initials,
    required this.color,
    this.time = 'Hace un momento',
    this.when = 'A coordinar',
    this.duration = 'A coordinar',
    this.materials = 'A coordinar entre ambas partes',
    this.isMine = false,
    this.urgent = false,
    this.applicants = 0,
    this.rating = '4.9',
    this.address = '',
  });
  final String id, title, description, location, owner, initials;
  final String time, when, duration, materials, rating;
  final String address;
  LimaZone? get zone => LimaLocations.find(location)?.zone;
  final Category category;
  final int amount, applicants;
  final Color color;
  final bool isMine, urgent;
}

class Application {
  const Application({
    required this.job,
    required this.amount,
    required this.message,
    required this.phone,
    this.email,
  });
  final Job job;
  final int amount;
  final String message;
  final String phone;
  final String? email;
}

enum AgreementStatus { pending, active, done }

class Agreement {
  Agreement({
    required this.id,
    required this.job,
    required this.amount,
    required this.scope,
    this.status = AgreementStatus.pending,
    this.sentByMe = false,
    this.when = 'A coordinar',
    this.duration = 'A coordinar',
  });
  final String id;
  final Job job;
  final int amount;
  final String scope, when, duration;
  final bool sentByMe;
  AgreementStatus status;
}
