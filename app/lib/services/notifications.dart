import 'dart:ui' show Color;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/logic.dart';
import '../data/models.dart';
import '../data/store.dart';

/// Agenda avisos locais (funcionam com o app fechado) para:
/// garantias, próximas manutenções por data e documentos a vencer.
/// Uma notificação que já chegou (para o histórico do sininho).
class NotificationRecord {
  final DateTime time;
  final String title;
  final String body;
  /// A que se refere: ex. "Troca de óleo · Garantia das peças".
  final String group;
  /// Quando o lembrete é: ex. "5 dias antes".
  final String when;
  NotificationRecord(this.time, this.title, this.body, {this.group = '', this.when = ''});

  Map<String, dynamic> toJson() =>
      {'t': time.toIso8601String(), 'title': title, 'body': body, 'group': group, 'when': when};
  static NotificationRecord fromJson(Map<String, dynamic> j) => NotificationRecord(
      DateTime.parse(j['t'] as String), j['title'] as String, j['body'] as String,
      group: (j['group'] ?? '').toString(), when: (j['when'] ?? '').toString());
  String get key => '${time.toIso8601String()}|$title|$body';
}

class Notifications extends ChangeNotifier {
  Notifications._();
  static final Notifications instance = Notifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _iconFallback = false;
  bool get ready => _ready;

  NotificationDetails get _details => NotificationDetails(
      android: _iconFallback
          ? const AndroidNotificationDetails('vencimentos', 'Vencimentos',
              channelDescription: 'Avisos de garantias, manutenções e documentos',
              importance: Importance.high,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher')
          : _channel);

  static const _channel = AndroidNotificationDetails(
    'vencimentos',
    'Vencimentos',
    channelDescription: 'Avisos de garantias, manutenções e documentos',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_notification',
    color: Color(0xFF2563EB),
  );

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final name = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(name.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
      }
      try {
        await _plugin.initialize(
          settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
        );
      } catch (_) {
        // Se o ícone próprio não estiver disponível, usa o ícone do app.
        _iconFallback = true;
        await _plugin.initialize(
          settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        );
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notificações indisponíveis: $e');
    }
    await _loadLog();
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> requestPermission() async => await _android?.requestNotificationsPermission() ?? true;

  /// Mostra uma notificação agora. Lança erro se o sistema não estiver pronto.
  Future<void> showTest() {
    if (!_ready) throw StateError('Notificações não inicializadas');
    _history.add(NotificationRecord(DateTime.now(), 'Notificações ativadas', 'Notificação de teste.'));
    _saveLog();
    notifyListeners();
    return _plugin.show(
        id: 99999,
        title: 'Notificações ativadas',
        body: 'Você será avisado antes de garantias, manutenções e documentos vencerem.',
        notificationDetails: _details,
      );
  }

  Future<File> _sentFile() async => File('${(await getApplicationDocumentsDirectory()).path}/avisos_enviados.txt');

  Future<Set<String>> _loadSent() async {
    try {
      final f = await _sentFile();
      if (!await f.exists()) return {};
      final today = dateToJson(DateTime.now())!;
      // Guarda só os avisos de hoje.
      return (await f.readAsLines()).where((l) => l.startsWith(today)).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveSent(Set<String> keys) async {
    try {
      await (await _sentFile()).writeAsString(keys.join('\n'));
    } catch (_) {}
  }

  // ---------------------------------------------------------------- histórico
  List<NotificationRecord> _history = [];
  List<NotificationRecord> _agenda = [];
  DateTime _lastSeen = DateTime.fromMillisecondsSinceEpoch(0);

  Future<File> _logFile() async => File('${(await getApplicationDocumentsDirectory()).path}/notificacoes.json');

  Future<void> _loadLog() async {
    try {
      final f = await _logFile();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      List<NotificationRecord> read(String k) =>
          ((j[k] as List?) ?? []).map((e) => NotificationRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      _history = read('history');
      _agenda = read('agenda');
      _lastSeen = DateTime.tryParse(j['lastSeen']?.toString() ?? '') ?? _lastSeen;
    } catch (_) {}
  }

  Future<void> _saveLog() async {
    try {
      // Guarda os 200 mais recentes.
      _history.sort((a, b) => b.time.compareTo(a.time));
      if (_history.length > 200) _history = _history.sublist(0, 200);
      await (await _logFile()).writeAsString(jsonEncode({
        'history': _history.map((e) => e.toJson()).toList(),
        'agenda': _agenda.map((e) => e.toJson()).toList(),
        'lastSeen': _lastSeen.toIso8601String(),
      }));
    } catch (_) {}
  }

  /// Move para o histórico os avisos agendados cujo horário já passou.
  void _promoteDue() {
    final now = DateTime.now();
    final keys = _history.map((e) => e.key).toSet();
    for (final a in _agenda.where((a) => !a.time.isAfter(now))) {
      if (keys.add(a.key)) _history.add(a);
    }
    _agenda.removeWhere((a) => !a.time.isAfter(now));
  }

  /// Notificações que já chegaram, da mais recente para a mais antiga.
  List<NotificationRecord> get history {
    _promoteDue();
    return [..._history]..sort((a, b) => b.time.compareTo(a.time));
  }

  /// Avisos agendados que ainda vão chegar, do mais próximo ao mais distante.
  List<NotificationRecord> get upcoming {
    final now = DateTime.now();
    return _agenda.where((a) => a.time.isAfter(now)).toList()..sort((a, b) => a.time.compareTo(b.time));
  }

  int get unreadCount => history.where((e) => e.time.isAfter(_lastSeen)).length;

  bool isUnread(NotificationRecord r) => r.time.isAfter(_lastSeen);

  Future<void> markAllSeen() async {
    _lastSeen = DateTime.now();
    await _saveLog();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history = [];
    _lastSeen = DateTime.now();
    await _saveLog();
    notifyListeners();
  }

  /// Apenas para a validação de telas: preenche a agenda com exemplos.
  @visibleForTesting
  Future<void> debugSetAgenda(AppStore store) async {
    final d = DateTime.now().add(const Duration(days: 40));
    _agenda = [
      for (final (days, label) in [(30, '30 dias antes'), (5, '5 dias antes'), (0, 'No dia')])
        NotificationRecord(d.subtract(Duration(days: days)), 'Garantia', 'x',
            group: 'Troca de óleo e filtro · Garantia das peças', when: label),
      for (final (days, label) in [(30, '30 dias antes'), (5, '5 dias antes'), (0, 'No dia')])
        NotificationRecord(d.add(const Duration(days: 60)).subtract(Duration(days: days)), 'Manutenção', 'x',
            group: 'Troca de óleo e filtro · Próxima manutenção', when: label),
    ];
    notifyListeners();
  }

  bool _running = false;
  bool _again = false;

  Future<void> rescheduleAll() async {
    if (!_ready) return;
    // Se já estiver agendando, refaz ao terminar (para não perder alterações).
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    _again = false;
    try {
      final store = AppStore.instance;
      _promoteDue(); // o que já chegou vai para o histórico antes de reagendar
      await _plugin.cancelAll();
      final items = <NotificationRecord>[];

      final now = DateTime.now();
      final sent = await _loadSent();
      final sendNow = <(String, String, String, String)>[];

      void at(DateTime day, int daysBefore, String title, String body, String group) {
        final d = day.subtract(Duration(days: daysBefore));
        final when = DateTime(d.year, d.month, d.day, 9);
        final label = daysBefore == 0 ? 'No dia' : (daysBefore == 1 ? 'Na véspera' : '$daysBefore dias antes');
        if (when.isAfter(now)) {
          items.add(NotificationRecord(when, title, body, group: group, when: label));
        } else if (d.year == now.year && d.month == now.month && d.day == now.day) {
          // O aviso de hoje (às 9h) já passou: envia agora, uma única vez.
          final key = '${dateToJson(d)}|$title|$body';
          if (!sent.contains(key)) sendNow.add((key, title, body, group));
        }
      }

      for (final w in store.warranties(onlyActiveVehicle: false)) {
        if (w.endDate == null || w.expired) continue;
        final m = w.maintenance;
        final k = w.kindLabel.toLowerCase();
        final g = '${m.name} · Garantia ${w.kind == WarrantyKind.parts ? 'das peças' : 'do serviço'}';
        at(w.endDate!, 30, 'Garantia de $k vence em 30 dias', '${m.name}: válida até ${fmtDate(w.endDate)}.', g);
        at(w.endDate!, 5, 'Garantia de $k vence em 5 dias',
            '${m.name}: válida até ${fmtDate(w.endDate)}. Se houver problema, procure a oficina agora.', g);
        at(w.endDate!, 0, 'Garantia de $k vence HOJE', '${m.name}: último dia da garantia.', g);
      }
      for (final m in store.maintenances) {
        if (m.nextDate == null) continue;
        final v = store.vehicle(m.vehicleId)?.name ?? '';
        final quando = fmtDate(m.nextDate);
        final g = '${m.name} · Próxima manutenção';
        if (m.alertDays > 5) {
          at(m.nextDate!, m.alertDays, 'Manutenção se aproximando', '${m.name} · $v · prevista para $quando.', g);
        }
        at(m.nextDate!, 5, 'Manutenção em 5 dias', '${m.name} · $v · prevista para $quando.', g);
        at(m.nextDate!, 0, 'Manutenção vence HOJE', '${m.name} · $v.', g);
      }
      for (final d in store.documents) {
        if (d.isPaid || d.dueDate == null) continue;
        final valor = d.amount > 0 ? ' · ${money(d.amount)}' : '';
        final g = '${d.name} · Vencimento do documento';
        at(d.dueDate!, 5, 'Documento vence em 5 dias', '${d.name}$valor.', g);
        at(d.dueDate!, 1, 'Documento vence amanhã', '${d.name}$valor.', g);
        at(d.dueDate!, 0, 'Documento vence HOJE', '${d.name}$valor.', g);
      }

      var nowId = 50000;
      for (final (key, title, body, group) in sendNow) {
        await _plugin.show(id: nowId++, title: title, body: body, notificationDetails: _details);
        sent.add(key);
        _history.add(NotificationRecord(now, title, body, group: group, when: 'No dia'));
      }
      if (sendNow.isNotEmpty) await _saveSent(sent);

      items.sort((a, b) => a.time.compareTo(b.time));
      _agenda = items.take(120).toList();
      await _saveLog();
      notifyListeners();
      var id = 1;
      // O Android limita a quantidade de alarmes por app; agenda os mais próximos.
      for (final r in _agenda) {
        await _plugin.zonedSchedule(
          id: id++,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.time, tz.local),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Falha ao agendar notificações: $e');
    } finally {
      _running = false;
    }
    if (_again) await rescheduleAll();
  }
}
