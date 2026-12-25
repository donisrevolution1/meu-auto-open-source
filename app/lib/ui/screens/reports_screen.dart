import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/logic.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'dashboard_screen.dart';
import 'finance_screen.dart';

/// Relatório de serviços e gastos com filtro por dia, mês ou intervalo.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

enum _Preset { today, thisMonth, lastMonth, last30, thisYear, custom }

class _ReportsScreenState extends State<ReportsScreen> {
  _Preset preset = _Preset.thisMonth;
  late DateTimeRange range = _rangeFor(_Preset.thisMonth);
  EntrySource? source; // null = todos

  static DateTimeRange _rangeFor(_Preset p) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return switch (p) {
      _Preset.today => DateTimeRange(start: today, end: today),
      _Preset.thisMonth => DateTimeRange(start: DateTime(n.year, n.month, 1), end: today),
      _Preset.lastMonth => DateTimeRange(start: DateTime(n.year, n.month - 1, 1), end: DateTime(n.year, n.month, 0)),
      _Preset.last30 => DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today),
      _Preset.thisYear => DateTimeRange(start: DateTime(n.year, 1, 1), end: today),
      _Preset.custom => DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today),
    };
  }

  Future<void> _choose(_Preset p) async {
    if (p == _Preset.custom) {
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
        initialDateRange: range,
        locale: const Locale('pt', 'BR'),
        helpText: 'Escolha o período',
        saveText: 'Aplicar',
      );
      if (r == null) return;
      setState(() {
        preset = p;
        range = r;
      });
      return;
    }
    setState(() {
      preset = p;
      range = _rangeFor(p);
    });
  }

  List<Entry> get _filtered {
    final start = dateOnly(range.start);
    final end = dateOnly(range.end);
    return store
        .entries()
        .where((e) => !dateOnly(e.date).isBefore(start) && !dateOnly(e.date).isAfter(end))
        .where((e) => source == null || e.source == source)
        .toList();
  }

  Future<void> _export(List<Entry> list) async {
    String cell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      ['Data', 'Veículo', 'Descrição', 'Categoria', 'Oficina / profissional', 'Valor'],
      for (final e in list)
        [
          fmtDate(e.date),
          store.vehicleLabel(e.vehicleId),
          e.description,
          e.category,
          e.source == EntrySource.maintenance
              ? store.whoDid(store.maintenances.firstWhere((m) => m.id == e.id))
              : '',
          e.amount.toStringAsFixed(2).replaceAll('.', ','),
        ],
    ];
    final csv = '﻿${rows.map((r) => r.map(cell).join(';')).join('\r\n')}';
    final f = await store.writeTempFile(
        'relatorio-${dateToFile(range.start)}-a-${dateToFile(range.end)}.csv', csv);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'text/csv')], subject: 'Relatório Meu Auto'));
  }

  static String dateToFile(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final list = _filtered;
          final total = list.fold(0.0, (a, e) => a + e.amount);
          final byCat = <String, double>{};
          for (final e in list) {
            byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
          }
          final cats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final services = list.where((e) => e.source == EntrySource.maintenance).length;
          final periodLabel = range.start == range.end
              ? fmtDate(range.start)
              : '${fmtDate(range.start)} a ${fmtDate(range.end)}';

          return Scaffold(
            appBar: AppBar(
              title: const Text('Relatórios'),
              actions: [
                IconButton(
                  tooltip: 'Exportar planilha',
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: list.isEmpty ? null : () => _export(list),
                ),
                const VehicleSwitcher(),
              ],
            ),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              // ------------------------------------------------ período
              const Text('Período', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (p, label) in const [
                  (_Preset.today, 'Hoje'),
                  (_Preset.thisMonth, 'Este mês'),
                  (_Preset.lastMonth, 'Mês passado'),
                  (_Preset.last30, 'Últimos 30 dias'),
                  (_Preset.thisYear, 'Este ano'),
                  (_Preset.custom, 'Escolher datas...'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: preset == p,
                    showCheckmark: false,
                    onSelected: (_) => _choose(p),
                  ),
              ]),
              const SizedBox(height: 16),
              const Text('Tipo', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (s, label) in const [
                  (null, 'Todos'),
                  (EntrySource.maintenance, 'Serviços'),
                  (EntrySource.fuel, 'Abastecimentos'),
                  (EntrySource.expense, 'Despesas'),
                  (EntrySource.document, 'Documentos'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: source == s,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => source = s),
                  ),
              ]),
              const SizedBox(height: 18),
              // ------------------------------------------------ resumo
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppColors.navy2, AppColors.navy]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(periodLabel, style: const TextStyle(color: Color(0xFFB8C6E3), fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(money(total),
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${plural(list.length, 'lançamento', 'lançamentos')} · ${plural(services, 'serviço realizado', 'serviços realizados')}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ]),
              ),
              if (cats.isNotEmpty) ...[
                const SectionTitle('Por categoria'),
                AppCard(
                  child: Column(children: [
                    for (final c in cats)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(child: Text(c.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text('${(c.value / (total == 0 ? 1 : total) * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(color: AppColors.muted)),
                          const SizedBox(width: 12),
                          Text(money(c.value), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                  ]),
                ),
              ],
              SectionTitle('Lançamentos', subtitle: list.isEmpty ? null : 'Toque para abrir'),
              if (list.isEmpty)
                const AppCard(
                    child: Text('Nada registrado neste período.', style: TextStyle(color: AppColors.muted)))
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(indent: 70),
                      EntryTile(list[i], onTap: () => openEntry(context, list[i])),
                    ],
                  ]),
                ),
            ]),
          );
        },
      );
}
