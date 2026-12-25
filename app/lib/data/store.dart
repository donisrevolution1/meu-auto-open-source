import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'logic.dart';
import 'models.dart';

enum AlertLevel { danger, warning, info }

enum AlertTarget { maintenance, warranty, document }

class AppAlert {
  final AlertLevel level;
  final AlertTarget target;
  final String title;
  final String subtitle;
  final String tag;
  final int rank;
  AppAlert(this.level, this.target, this.title, this.subtitle, this.tag, this.rank);
}

String newId() {
  final r = Random();
  return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      List.generate(5, (_) => r.nextInt(36).toRadixString(36)).join();
}

/// Estado central do app. Guarda tudo em um arquivo JSON no armazenamento
/// privado do aplicativo (mesmo formato do backup).
class AppStore extends ChangeNotifier {
  AppStore._();
  static final AppStore instance = AppStore._();

  static const _fileName = 'meu_auto_data.json';
  static const schemaVersion = 2;

  late Directory _dir;
  bool loaded = false;

  List<Vehicle> vehicles = [];
  List<Maintenance> maintenances = [];
  List<ServiceItem> services = [];
  List<Partner> partners = [];
  List<Fuel> fuels = [];
  List<Expense> expenses = [];
  List<VehicleDocument> documents = [];
  Map<String, List<String>> customOptions = {};
  String? activeVehicleId;
  DateTime? lastBackupAt;

  /// Chamado depois de cada alteração (ex.: reagendar notificações).
  VoidCallback? onDataChanged;

  Directory get attachmentsDir => Directory('${_dir.path}/anexos');

  // ------------------------------------------------------------ persistência

  Future<void> load() async {
    _dir = await getApplicationDocumentsDirectory();
    final f = File('${_dir.path}/$_fileName');
    if (await f.exists()) {
      try {
        _applyJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      } catch (_) {
        // Arquivo corrompido: mantém uma cópia para recuperação manual.
        await f.copy('${_dir.path}/$_fileName.corrompido-${DateTime.now().millisecondsSinceEpoch}');
      }
    }
    loaded = true;
    notifyListeners();
  }

  void _applyJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    vehicles = list('vehicles').map(Vehicle.fromJson).toList();
    maintenances = list('maintenances').map(Maintenance.fromJson).toList();
    services = list('services').map(ServiceItem.fromJson).toList();
    partners = list('partners').map(Partner.fromJson).toList();
    fuels = list('fuels').map(Fuel.fromJson).toList();
    expenses = list('expenses').map(Expense.fromJson).toList();
    documents = list('documents').map(VehicleDocument.fromJson).toList();
    customOptions = {};
    final co = j['customOptions'];
    if (co is Map) {
      co.forEach((k, v) {
        if (v is List) customOptions[k.toString()] = v.map((e) => e.toString()).toList();
      });
    }
    lastBackupAt = DateTime.tryParse(j['lastBackupAt']?.toString() ?? '');
    final av = j['activeVehicle']?.toString();
    activeVehicleId = (av == null || av == 'all' || !vehicles.any((v) => v.id == av)) ? null : av;
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'vehicles': vehicles.map((e) => e.toJson()).toList(),
        'maintenances': maintenances.map((e) => e.toJson()).toList(),
        'services': services.map((e) => e.toJson()).toList(),
        'partners': partners.map((e) => e.toJson()).toList(),
        'fuels': fuels.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'documents': documents.map((e) => e.toJson()).toList(),
        'customOptions': customOptions,
        'activeVehicle': activeVehicleId ?? 'all',
        'lastBackupAt': lastBackupAt?.toIso8601String(),
      };

  Future<void> _persist() async {
    final f = File('${_dir.path}/$_fileName');
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(toJson()), flush: true);
    await tmp.rename(f.path);
  }

  Future<void> _commit() async {
    notifyListeners();
    await _persist();
    onDataChanged?.call();
  }

  // ------------------------------------------------------------- consultas

  Vehicle? vehicle(String? id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  Partner? partner(String? id) {
    for (final p in partners) {
      if (p.id == id) return p;
    }
    return null;
  }

  Vehicle? get activeVehicle => vehicle(activeVehicleId);

  List<Partner> get establishments =>
      partners.where((p) => !p.isProfessional).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  List<Partner> get professionals =>
      partners.where((p) => p.isProfessional).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// "Oficina Central · João" — quem fez o serviço, para exibir nas listas.
  String whoDid(Maintenance m) {
    final est = partner(m.partnerId)?.name ?? m.shop;
    final pro = partner(m.professionalId)?.name ?? m.professional;
    return [est, pro].where((e) => e.isNotEmpty).join(' · ');
  }

  bool matches(String vehicleId) => activeVehicleId == null || vehicleId == activeVehicleId;

  String vehicleLabel(String id) => vehicle(id)?.label ?? 'Veículo removido';

  double odometerOf(String vehicleId) => vehicle(vehicleId)?.odometer ?? 0;

  List<String> options(String key, List<String> defaults) {
    final extra = customOptions[key] ?? [];
    return [...defaults, ...extra.where((e) => !defaults.contains(e))];
  }

  Future<void> addOption(String key, String value) async {
    final v = value.trim();
    if (v.isEmpty) return;
    final list = customOptions.putIfAbsent(key, () => []);
    if (!list.any((e) => e.toLowerCase() == v.toLowerCase())) list.add(v);
    await _commit();
  }

  Future<void> removeOption(String key, String value) async {
    customOptions[key]?.remove(value);
    await _commit();
  }

  List<Warranty> warranties({bool onlyActiveVehicle = true}) => maintenances
      .where((m) => !onlyActiveVehicle || matches(m.vehicleId))
      .expand((m) => warrantiesOf(m, odometerOf(m.vehicleId)))
      .toList();

  List<Entry> entries({bool onlyActiveVehicle = true}) {
    final out = <Entry>[
      ...expenses.map((e) => Entry(e.id, e.vehicleId, e.date, e.description, e.category, e.amount, EntrySource.expense)),
      ...maintenances.map((m) => Entry(m.id, m.vehicleId, m.date, m.name, 'Manutenção', m.amount, EntrySource.maintenance)),
      ...fuels.map((f) => Entry(f.id, f.vehicleId, f.date, 'Abastecimento · ${f.fuelType}', 'Combustível', f.total, EntrySource.fuel)),
      // Documentos só contam como gasto depois de pagos.
      ...documents.where((d) => d.isPaid && d.amount > 0).map((d) => Entry(d.id, d.vehicleId, d.paidDate!, d.name,
          d.type == 'Seguro' ? 'Seguro' : 'Impostos e taxas', d.amount, EntrySource.document)),
    ];
    out.removeWhere((e) => onlyActiveVehicle && !matches(e.vehicleId));
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  double spentInMonth(DateTime month) => entries()
      .where((e) => e.date.year == month.year && e.date.month == month.month)
      .fold(0.0, (a, e) => a + e.amount);

  /// Consumo médio (km/L) a partir dos abastecimentos com odômetro.
  double? averageConsumption(String? vehicleId) {
    final list = fuels.where((f) => (vehicleId == null || f.vehicleId == vehicleId) && f.odometer > 0).toList()
      ..sort((a, b) => a.odometer.compareTo(b.odometer));
    if (vehicleId == null) return null;
    // Só mede entre tanques completos, somando os abastecimentos parciais
    // do caminho: é o consumo real, sem distorção de tanque pela metade.
    double kmSum = 0, liters = 0, pendingLiters = 0;
    double? lastFullOdo;
    for (final f in list) {
      if (lastFullOdo == null) {
        if (f.fullTank) lastFullOdo = f.odometer;
        continue;
      }
      pendingLiters += f.liters;
      if (f.fullTank && f.odometer > lastFullOdo) {
        kmSum += f.odometer - lastFullOdo;
        liters += pendingLiters;
        pendingLiters = 0;
        lastFullOdo = f.odometer;
      }
    }
    return liters > 0 && kmSum > 0 ? kmSum / liters : null;
  }

  List<AppAlert> alerts() {
    final out = <AppAlert>[];
    for (final m in maintenances.where((m) => matches(m.vehicleId))) {
      final d = dueOf(m, odometerOf(m.vehicleId));
      if (!d.due) continue;
      final parts = <String>[
        if (m.nextOdo != null) 'Previsto para ${km(m.nextOdo!)}',
        if (m.nextDate != null) fmtDate(m.nextDate),
      ];
      out.add(AppAlert(d.overdue ? AlertLevel.danger : AlertLevel.warning, AlertTarget.maintenance,
          m.name, [vehicle(m.vehicleId)?.name ?? '', ...parts].where((e) => e.isNotEmpty).join(' · '), d.overdue ? 'Atrasada' : 'Próxima', d.overdue ? 0 : 2));
    }
    for (final w in warranties().where((w) => w.soon)) {
      out.add(AppAlert(AlertLevel.info, AlertTarget.warranty, 'Garantia de ${w.kindLabel.toLowerCase()} · ${w.maintenance.name}',
          'Válida até ${w.until} · ${w.remaining}', 'Garantia', 1));
    }
    for (final d in documents.where((d) => matches(d.vehicleId) && !d.isPaid && d.dueDate != null)) {
      final days = daysUntil(d.dueDate!);
      if (days > 30) continue;
      out.add(AppAlert(days < 0 ? AlertLevel.danger : AlertLevel.warning, AlertTarget.document,
          d.name, '${vehicle(d.vehicleId)?.name ?? ''} · vence ${fmtDate(d.dueDate)} · ${daysText(days)}',
          days < 0 ? 'Vencido' : 'Documento', days < 0 ? 0 : 2));
    }
    out.sort((a, b) => a.rank.compareTo(b.rank));
    return out;
  }

  // ------------------------------------------------------------- alterações

  Future<void> setActiveVehicle(String? id) async {
    activeVehicleId = id;
    await _commit();
  }

  void _bumpOdometer(String vehicleId, double odo) {
    final v = vehicle(vehicleId);
    if (v != null && odo > v.odometer) v.odometer = odo;
  }

  Future<void> _upsert<T>(List<T> list, T item, String Function(T) id) async {
    final i = list.indexWhere((e) => id(e) == id(item));
    if (i >= 0) {
      list[i] = item;
    } else {
      list.add(item);
    }
    await _commit();
  }

  Future<void> saveVehicle(Vehicle v) async {
    final isFirst = vehicles.isEmpty;
    await _upsert(vehicles, v, (e) => e.id);
    if (isFirst) await setActiveVehicle(v.id);
  }

  Future<void> saveMaintenance(Maintenance m) {
    _bumpOdometer(m.vehicleId, m.odometer);
    return _upsert(maintenances, m, (e) => e.id);
  }

  Future<void> saveService(ServiceItem s) => _upsert(services, s, (e) => e.id);
  Future<void> savePartner(Partner p) => _upsert(partners, p, (e) => e.id);

  Future<void> saveFuel(Fuel f) {
    _bumpOdometer(f.vehicleId, f.odometer);
    return _upsert(fuels, f, (e) => e.id);
  }

  Future<void> saveExpense(Expense e) => _upsert(expenses, e, (x) => x.id);
  Future<void> saveDocument(VehicleDocument d) => _upsert(documents, d, (e) => e.id);

  Future<void> updateOdometer(String vehicleId, double value) async {
    vehicle(vehicleId)?.odometer = value;
    await _commit();
  }

  Future<void> deleteVehicle(String id) async {
    vehicles.removeWhere((e) => e.id == id);
    for (final m in maintenances.where((e) => e.vehicleId == id)) {
      m.attachments.forEach(_deleteAttachment);
    }
    maintenances.removeWhere((e) => e.vehicleId == id);
    fuels.removeWhere((e) => e.vehicleId == id);
    expenses.removeWhere((e) => e.vehicleId == id);
    for (final d in documents.where((e) => e.vehicleId == id)) {
      _deleteAttachment(d.attachmentPath);
    }
    documents.removeWhere((e) => e.vehicleId == id);
    if (activeVehicleId == id) activeVehicleId = null;
    await _commit();
  }

  Future<void> deleteMaintenance(String id) async {
    for (final m in maintenances.where((e) => e.id == id)) {
      m.attachments.forEach(_deleteAttachment);
    }
    maintenances.removeWhere((e) => e.id == id);
    await _commit();
  }

  Future<void> deleteService(String id) async {
    services.removeWhere((e) => e.id == id);
    await _commit();
  }

  Future<void> deletePartner(String id) async {
    partners.removeWhere((e) => e.id == id);
    for (final p in partners.where((p) => p.establishmentId == id)) {
      p.establishmentId = null;
    }
    await _commit();
  }

  Future<void> deleteFuel(String id) async {
    fuels.removeWhere((e) => e.id == id);
    await _commit();
  }

  Future<void> deleteExpense(String id) async {
    expenses.removeWhere((e) => e.id == id);
    await _commit();
  }

  Future<void> deleteDocument(String id) async {
    for (final d in documents.where((e) => e.id == id)) {
      _deleteAttachment(d.attachmentPath);
    }
    documents.removeWhere((e) => e.id == id);
    await _commit();
  }

  void _deleteAttachment(String path) {
    if (path.isEmpty) return;
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  }

  /// Copia um arquivo escolhido pelo usuário para a pasta privada do app.
  Future<String> storeAttachment(String sourcePath) async {
    await attachmentsDir.create(recursive: true);
    final ext = sourcePath.contains('.') ? sourcePath.substring(sourcePath.lastIndexOf('.')) : '';
    final dest = '${attachmentsDir.path}/${newId()}$ext';
    await File(sourcePath).copy(dest);
    return dest;
  }

  // ------------------------------------------------------- backup / importação

  /// Gera o backup completo. Os anexos vão embutidos (base64) para que o
  /// arquivo funcione sozinho em outro aparelho.
  Future<String> exportBackup() async {
    lastBackupAt = DateTime.now();
    await _persist();
    final j = toJson();
    final docs = <Map<String, dynamic>>[];
    for (final d in documents) {
      final m = d.toJson();
      m.remove('attachmentPath');
      if (d.attachmentPath.isNotEmpty && File(d.attachmentPath).existsSync()) {
        final bytes = await File(d.attachmentPath).readAsBytes();
        final type = d.attachmentType.isEmpty ? 'application/octet-stream' : d.attachmentType;
        m['fileData'] = 'data:$type;base64,${base64Encode(bytes)}';
        m['fileType'] = type;
      }
      docs.add(m);
    }
    j['documents'] = docs;
    final maints = <Map<String, dynamic>>[];
    for (final m in maintenances) {
      final mj = m.toJson();
      final files = <Map<String, String>>[];
      for (final path in m.attachments) {
        final f = File(path);
        if (!f.existsSync()) continue;
        files.add({'name': path.split('/').last, 'data': base64Encode(await f.readAsBytes())});
      }
      mj['attachments'] = <String>[];
      mj['attachmentFiles'] = files;
      maints.add(mj);
    }
    j['maintenances'] = maints;
    j['exportedAt'] = DateTime.now().toIso8601String();
    j['app'] = 'Meu Auto Android';
    return const JsonEncoder.withIndent('  ').convert(j);
  }

  /// Valida o arquivo e devolve a contagem de registros, sem alterar nada.
  Map<String, int> validateBackup(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['vehicles'] is! List) {
      throw const FormatException('Arquivo de backup inválido.');
    }
    final counts = <String, int>{};
    for (final k in ['vehicles', 'maintenances', 'services', 'partners', 'fuels', 'expenses', 'documents']) {
      final v = decoded[k];
      if (v != null && v is! List) throw FormatException('Backup inválido: campo $k incorreto.');
      counts[k] = (v as List?)?.whereType<Map>().length ?? 0;
    }
    if (counts['vehicles'] == 0) throw const FormatException('Backup sem veículos.');
    return counts;
  }

  /// Importa um backup (do app novo ou da versão web anterior).
  /// Substitui todos os dados atuais.
  Future<void> importBackup(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['vehicles'] is! List) {
      throw const FormatException('Arquivo de backup inválido.');
    }
    final j = Map<String, dynamic>.from(decoded);
    // Cópia de segurança dos dados atuais antes de substituir: se o arquivo
    // importado estiver errado, nada se perde.
    if (vehicles.isNotEmpty) {
      final safety = File('${_dir.path}/antes-da-importacao-${DateTime.now().millisecondsSinceEpoch}.json');
      await safety.writeAsString(await exportBackup(), flush: true);
    }
    // Extrai os anexos embutidos para arquivos.
    final docs = <Map<String, dynamic>>[];
    for (final raw in (j['documents'] as List? ?? []).whereType<Map>()) {
      final d = Map<String, dynamic>.from(raw);
      final data = d['fileData']?.toString() ?? '';
      d['attachmentPath'] = '';
      if (data.startsWith('data:') && data.contains('base64,')) {
        final type = data.substring(5, data.indexOf(';'));
        final ext = type.contains('pdf') ? '.pdf' : type.contains('png') ? '.png' : '.jpg';
        await attachmentsDir.create(recursive: true);
        final f = File('${attachmentsDir.path}/${newId()}$ext');
        await f.writeAsBytes(base64Decode(data.substring(data.indexOf('base64,') + 7)));
        d['attachmentPath'] = f.path;
        d['attachmentType'] = type;
      }
      d.remove('fileData');
      docs.add(d);
    }
    j['documents'] = docs;
    final maints = <Map<String, dynamic>>[];
    for (final raw in (j['maintenances'] as List? ?? []).whereType<Map>()) {
      final m = Map<String, dynamic>.from(raw);
      final paths = <String>[];
      for (final f in (m['attachmentFiles'] as List? ?? []).whereType<Map>()) {
        final name = f['name']?.toString() ?? '';
        final ext = name.contains('.') ? name.substring(name.lastIndexOf('.')) : '.jpg';
        await attachmentsDir.create(recursive: true);
        final out = File('${attachmentsDir.path}/${newId()}$ext');
        await out.writeAsBytes(base64Decode(f['data']?.toString() ?? ''));
        paths.add(out.path);
      }
      m['attachments'] = paths;
      m.remove('attachmentFiles');
      maints.add(m);
    }
    j['maintenances'] = maints;
    _applyJson(j);
    await _commit();
  }

  String exportCsv() {
    String cell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      ['Veículo', 'Descrição', 'Categoria', 'Data', 'Valor'],
      ...entries(onlyActiveVehicle: false).map((e) => [
            vehicleLabel(e.vehicleId),
            e.description,
            e.category,
            fmtDate(e.date),
            e.amount.toStringAsFixed(2).replaceAll('.', ','),
          ]),
    ];
    return '﻿${rows.map((r) => r.map(cell).join(';')).join('\r\n')}';
  }

  Future<void> clearAll() async {
    if (await attachmentsDir.exists()) await attachmentsDir.delete(recursive: true);
    _applyJson({'vehicles': []});
    await _commit();
  }

  Future<File> writeTempFile(String name, String content) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsString(content);
    return f;
  }
}
