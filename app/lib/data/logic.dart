import 'package:intl/intl.dart';

import 'models.dart';

final _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
final _num = NumberFormat.decimalPattern('pt_BR');
final _date = DateFormat('dd/MM/yyyy', 'pt_BR');
final _dateShort = DateFormat("d 'de' MMM", 'pt_BR');
final _month = DateFormat('MMM', 'pt_BR');

String money(num v) => _money.format(v);
String km(num v) => '${_num.format(v.round())} km';
String numFmt(num v, {int decimals = 0}) =>
    NumberFormat.decimalPatternDigits(locale: 'pt_BR', decimalDigits: decimals).format(v);
String fmtDate(DateTime? d) => d == null ? '—' : _date.format(d);
String fmtDateShort(DateTime? d) => d == null ? '—' : _dateShort.format(d);
String monthName(DateTime d) => DateFormat('MMMM', 'pt_BR').format(d);

String monthLabel(DateTime d) {
  final s = _month.format(d).replaceAll('.', '');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
int daysUntil(DateTime d) => dateOnly(d).difference(dateOnly(DateTime.now())).inDays;

DateTime addMonths(DateTime d, int months) {
  final y = d.year + ((d.month - 1 + months) ~/ 12);
  final m = (d.month - 1 + months) % 12 + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > lastDay ? lastDay : d.day);
}

String plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String daysText(int days) {
  if (days < 0) return 'venceu há ${plural(-days, 'dia', 'dias')}';
  if (days == 0) return 'vence hoje';
  if (days == 1) return 'vence amanhã';
  return 'faltam ${plural(days, 'dia', 'dias')}';
}

// ---------------------------------------------------------------- Garantias

enum WarrantyKind { service, parts }

enum WarrantyStatus { active, soon, expired }

class Warranty {
  final Maintenance maintenance;
  final WarrantyKind kind;
  final DateTime? endDate;
  final double? endKm;
  final int? daysLeft;
  final double? kmLeft;

  Warranty({
    required this.maintenance,
    required this.kind,
    this.endDate,
    this.endKm,
    this.daysLeft,
    this.kmLeft,
  });

  String get kindLabel => kind == WarrantyKind.service ? 'Serviço' : 'Peças';

  bool get expired => (daysLeft != null && daysLeft! < 0) || (kmLeft != null && kmLeft! <= 0);
  bool get soon => !expired && ((daysLeft != null && daysLeft! <= 30) || (kmLeft != null && kmLeft! <= 1000));
  WarrantyStatus get status => expired
      ? WarrantyStatus.expired
      : soon
          ? WarrantyStatus.soon
          : WarrantyStatus.active;

  String get until => [
        if (endDate != null) fmtDate(endDate),
        if (endKm != null) km(endKm!),
      ].join(' ou ');

  String get remaining => [
        if (daysLeft != null) daysText(daysLeft!),
        if (kmLeft != null) (kmLeft! <= 0 ? 'km excedido' : 'restam ${km(kmLeft!)}'),
      ].join(' · ');
}

List<Warranty> warrantiesOf(Maintenance m, double currentOdometer) {
  final out = <Warranty>[];
  void add(WarrantyKind kind, int? months, double? kmLimit) {
    final mo = months ?? 0;
    final k = kmLimit ?? 0;
    if (mo <= 0 && k <= 0) return;
    final end = mo > 0 ? addMonths(m.date, mo) : null;
    final endKm = k > 0 ? m.odometer + k : null;
    out.add(Warranty(
      maintenance: m,
      kind: kind,
      endDate: end,
      endKm: endKm,
      daysLeft: end == null ? null : daysUntil(end),
      kmLeft: endKm == null ? null : endKm - currentOdometer,
    ));
  }

  add(WarrantyKind.service, m.warrantyServiceMonths, m.warrantyServiceKm);
  add(WarrantyKind.parts, m.warrantyPartsMonths, m.warrantyPartsKm);
  return out;
}

// ------------------------------------------------- Próxima manutenção (revisão)

class DueInfo {
  final bool due;
  final bool overdue;
  final int? daysLeft;
  final double? kmLeft;
  DueInfo(this.due, this.overdue, this.daysLeft, this.kmLeft);
}

DueInfo dueOf(Maintenance m, double currentOdometer) {
  final kmLeft = m.nextOdo == null ? null : m.nextOdo! - currentOdometer;
  final daysLeft = m.nextDate == null ? null : daysUntil(m.nextDate!);
  final overdue = (kmLeft != null && kmLeft <= 0) || (daysLeft != null && daysLeft < 0);
  final due = overdue || (kmLeft != null && kmLeft <= m.alertKm) || (daysLeft != null && daysLeft <= m.alertDays);
  return DueInfo(due, overdue, daysLeft, kmLeft);
}

// ------------------------------------------------------------ Lançamentos

enum EntrySource { maintenance, fuel, expense, document }

class Entry {
  final String id;
  final String vehicleId;
  final DateTime date;
  final String description;
  final String category;
  final double amount;
  final EntrySource source;
  Entry(this.id, this.vehicleId, this.date, this.description, this.category, this.amount, this.source);
}
