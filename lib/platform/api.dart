import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

String operationId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
List<Json> records(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
Json object(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};

class ApiFailure implements Exception {
  const ApiFailure(
    this.message, {
    this.code = 'network',
    this.fields = const {},
  });
  final String message, code;
  final Json fields;
  @override
  String toString() => message;
}

class PlansolApi {
  PlansolApi({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment(
      'PLANSOL_API_URL',
      defaultValue: 'http://127.0.0.1:8765/api',
    ),
  }) : client = client ?? http.Client();
  final http.Client client;
  final String baseUrl;
  String? token;
  VoidCallback? onSessionExpired;

  Future<Json> request(
    String method,
    String path, {
    Json? data,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$baseUrl/$path')
        .replace(queryParameters: query?.isEmpty == true ? null : query);
    final request = http.Request(method, uri)
      ..headers['Content-Type'] = 'application/json; charset=utf-8';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (data != null) request.body = jsonEncode(data);
    try {
      final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 15)),
      ).timeout(const Duration(seconds: 20));
      final result = object(jsonDecode(utf8.decode(response.bodyBytes)));
      if (response.statusCode >= 400) {
        if (result['error'] == 'unauthorized') onSessionExpired?.call();
        throw ApiFailure(
          result['message'] as String? ?? 'No pudimos completar la acción.',
          code: result['error'] as String? ?? 'server',
          fields: object(result['fields']),
        );
      }
      return result;
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure(
        'No pudimos conectar. Conservamos lo escrito; revisa la conexión y vuelve a intentar.',
      );
    }
  }

  Future<Json> get(String path, [Map<String, String>? query]) =>
      request('GET', path, query: query);
  Future<Json> post(String path, [Json? data]) =>
      request('POST', path, data: data);
  Future<Json> put(String path, Json data) => request('PUT', path, data: data);
  Future<Json> delete(String path, [Json? data]) =>
      request('DELETE', path, data: data);
  void dispose() => client.close();
}

/// All authority stays on the server. This model owns only the current UI session.
class EmploymentModel extends ChangeNotifier {
  EmploymentModel({
    PlansolApi? api,
    this.storage = const FlutterSecureStorage(),
    this.persist = true,
  }) : api = api ?? PlansolApi() {
    this.api.onSessionExpired = expire;
  }
  final PlansolApi api;
  final FlutterSecureStorage storage;
  final bool persist;
  Json? user;
  List<Json> memberships = [];
  String? organization;
  bool restoring = true;
  String? sessionError;
  final Map<String, Json> drafts = {};
  Timer? _writeTimer;
  int _generation = 0;
  Future<void> _storageQueue = Future.value();

  bool get signedIn => user != null;
  bool get moderator => user?['role'] == 'moderator';
  String get userId => user?['id'] as String? ?? '';

  Future<void> initialize() async {
    restoring = true;
    sessionError = null;
    notifyListeners();
    try {
      if (persist) api.token = await storage.read(key: 'plansol.session');
      if (api.token != null) {
        await refreshSession();
        if (persist) {
          final cached = await storage.read(key: 'plansol.drafts.$userId');
          if (cached != null) {
            for (final entry in object(jsonDecode(cached)).entries) {
              drafts[entry.key] = object(entry.value);
            }
          }
        }
      }
    } catch (e) {
      sessionError = '$e';
    }
    restoring = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final session = await api.post('auth/login', {
      'email': email,
      'password': password,
    });
    api.token = session['token'] as String;
    if (persist) await storage.write(key: 'plansol.session', value: api.token);
    _setSession(session);
  }

  void _setSession(Json session) {
    user = object(session['user']);
    memberships = records(session['memberships']);
    if (!memberships.any((m) => m['org_id'] == organization)) {
      organization = null;
    }
    notifyListeners();
  }

  Future<void> refreshSession() async => _setSession(await api.get('me'));

  void remember(String jobId, Json draft) {
    drafts[jobId] = Map.of(draft);
    _writeTimer?.cancel();
    _writeTimer = Timer(const Duration(milliseconds: 250), flushDrafts);
  }

  Future<void> flushDrafts() async {
    if (!persist || !signedIn) return;
    final key = 'plansol.drafts.$userId';
    final value = jsonEncode(drafts);
    final generation = _generation;
    _storageQueue = _storageQueue
        .then((_) async {
          if (generation == _generation) {
            await storage.write(key: key, value: value);
          }
        })
        .catchError((Object _) {});
    await _storageQueue;
  }

  Future<void> clearDraft(String jobId) async {
    drafts.remove(jobId);
    await flushDrafts();
  }

  Future<void> logout() async {
    // Require server confirmation so the token really is revoked.
    await api.post('auth/logout');
    await _clearPrivate();
  }

  void expire() {
    unawaited(_clearPrivate());
  }

  Future<void> _clearPrivate() async {
    final oldId = userId;
    _generation++;
    _writeTimer?.cancel();
    api.token = null;
    user = null;
    memberships = [];
    organization = null;
    drafts.clear();
    notifyListeners();
    await _storageQueue;
    if (persist) {
      await storage.delete(key: 'plansol.session');
      if (oldId.isNotEmpty) await storage.delete(key: 'plansol.drafts.$oldId');
    }
  }

  void switchOrganization(String? value) {
    organization = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _writeTimer?.cancel();
    api.dispose();
    super.dispose();
  }
}

const employmentTypes = {
  'internship': 'Prácticas',
  'part_time': 'Medio tiempo',
  'full_time': 'Tiempo completo',
  'temporary': 'Temporal',
  'gig': 'Trabajo puntual',
};
const employmentModes = {
  'onsite': 'Presencial',
  'hybrid': 'Híbrido',
  'remote': 'Remoto desde Lima',
};
const employmentLevels = {
  'none': 'Sin experiencia',
  'junior': 'Experiencia inicial',
  'experienced': 'Con experiencia',
};
const salaryPeriods = {
  'month': 'mes',
  'day': 'día',
  'hour': 'hora',
  'job': 'trabajo',
};
const stateLabels = {
  'draft': 'Borrador',
  'in_review': 'En revisión',
  'published': 'Publicada',
  'paused': 'En pausa',
  'closed': 'Cerrada',
  'removed': 'Retirada',
  'submitted': 'Enviada',
  'interviewing': 'Entrevista',
  'offer': 'Oferta recibida',
  'hired': 'Contratación confirmada',
  'rejected': 'No seleccionada',
  'withdrawn': 'Retirada por ti',
  'offer_declined': 'Oferta declinada',
  'opened': 'Sitio abierto',
  'self_reported_applied': 'Postulado · registrado por ti',
  'self_reported_interview': 'Entrevista · registrada por ti',
  'proposed': 'Propuesta',
  'confirmed': 'Confirmada',
  'rescheduled': 'Nuevo horario propuesto',
  'change_requested': 'Otro horario solicitado',
  'cancelled': 'Cancelada',
  'completed': 'Completada',
  'declined': 'Declinada',
  'pending': 'Pendiente de revisión',
  'approved': 'Revisada',
  'corrections': 'Requiere correcciones',
  'accepted': 'Aceptado',
};
String stateLabel(dynamic state) => stateLabels[state] ?? '$state';
String salary(Json job) => job['salary_min'] == null
    ? 'Sueldo no publicado'
    : 'S/ ${job['salary_min']}${job['salary_max'] != job['salary_min'] ? ' – ${job['salary_max']}' : ''} / ${salaryPeriods[job['period']] ?? 'mes'}';
String limaDate(dynamic value, {bool time = false}) {
  final date = DateTime.tryParse('$value')
      ?.toUtc()
      .subtract(const Duration(hours: 5));
  if (date == null) return '';
  final base =
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  return time
      ? '$base · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} (Lima)'
      : base;
}
