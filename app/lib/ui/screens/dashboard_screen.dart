import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../home_shell.dart';
import '../theme.dart';
import '../widgets.dart';
import 'documents_screen.dart';
import 'maintenance_screen.dart';
import 'notifications_screen.dart';
import 'vehicles_screen.dart';

/// Painel principal: visão completa de gastos, garantias, vencimentos e frota.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final entries = store.entries();
    final thisMonth = store.spentInMonth(now);
    final lastMonth = store.spentInMonth(DateTime(now.year, now.month - 1));
    final year = entries.where((e) => e.date.year == now.year).fold(0.0, (a, e) => a + e.amount);
    final total = entries.fold(0.0, (a, e) => a + e.amount);
    final ws = store.warranties();
    final wOpen = ws.where((w) => !w.expired).toList();
    final wSoon = ws.where((w) => w.soon).length;
    final due = store.maintenances.where((m) => store.matches(m.vehicleId) && dueOf(m, store.odometerOf(m.vehicleId)).due);
    final overdue = due.where((m) => dueOf(m, store.odometerOf(m.vehicleId)).overdue).length;
    final docsDue = store.documents
        .where((d) => store.matches(d.vehicleId) && !d.isPaid && d.dueDate != null && daysUntil(d.dueDate!) <= 30)
        .length;
    final v = store.activeVehicle;
    final consumption = store.averageConsumption(v?.id);
    final costKm = _costPerKm();
    final deadlines = store.alerts().where((a) => a.target != AlertTarget.warranty).toList();

    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: _Header(thisMonth: thisMonth, lastMonth: lastMonth, year: year, total: total, costKm: costKm),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        sliver: SliverList.list(children: [
          if (store.vehicles.isEmpty) const _Onboarding(),
          // ------------------------------------------------ indicadores
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              _Kpi(
                icon: Icons.verified_user_rounded,
                tone: Tone.green,
                label: 'Garantias',
                value: '${wOpen.length}',
                foot: wSoon > 0 ? '$wSoon vencendo' : 'Nenhuma vencendo',
                footTone: wSoon > 0 ? Tone.amber : null,
                onTap: () => HomeShell.goTo(context, HomeShell.tabWarranty),
              ),
              _Kpi(
                icon: Icons.build_circle_rounded,
                tone: Tone.amber,
                label: 'Manutenções',
                value: '${due.length}',
                foot: overdue > 0 ? '$overdue atrasada(s)' : (due.isEmpty ? 'Em dia' : 'A fazer em breve'),
                footTone: overdue > 0 ? Tone.red : null,
                onTap: () => HomeShell.goTo(context, HomeShell.tabMaintenance),
              ),
              _Kpi(
                icon: Icons.description_rounded,
                tone: Tone.red,
                label: 'Documentos',
                value: '$docsDue',
                foot: docsDue > 0 ? 'A vencer / vencidos' : 'Nada vencendo',
                footTone: docsDue > 0 ? Tone.amber : null,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DocumentsScreen())),
              ),
              _Kpi(
                icon: v == null ? Icons.garage_rounded : Icons.speed_rounded,
                tone: Tone.blue,
                label: v == null ? 'Veículos' : 'Odômetro',
                value: v == null ? '${store.vehicles.length}' : km(v.odometer),
                foot: v == null
                    ? 'Toque para gerenciar'
                    : consumption == null
                        ? 'Toque para atualizar'
                        : 'Consumo ${numFmt(consumption, decimals: 1)} km/L',
                onTap: () => v == null
                    ? Navigator.push(context, MaterialPageRoute(builder: (_) => const VehiclesScreen()))
                    : updateOdometerDialog(context, v),
              ),
            ],
          ),

          // ------------------------------------------------ garantias
          SectionTitle('Garantias a vencer',
              subtitle: 'Use a garantia antes de acabar',
              trailing: TextButton(
                  onPressed: () => HomeShell.goTo(context, HomeShell.tabWarranty), child: const Text('Ver todas'))),
          _WarrantyPanel(wOpen),

          // ------------------------------------------------ vencimentos
          SectionTitle('Próximos vencimentos', subtitle: 'Manutenções e documentos'),
          if (deadlines.isEmpty)
            const _OkCard('Nenhuma manutenção ou documento vencendo nos próximos 30 dias.')
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < min(deadlines.length, 5); i++) ...[
                  if (i > 0) const Divider(indent: 70),
                  _AlertTile(deadlines[i]),
                ],
              ]),
            ),

          // ------------------------------------------------ gastos
          SectionTitle('Gastos por mês', subtitle: 'Escolha o período'),
          AppCard(child: _MonthlyChart()),
          SectionTitle('Para onde vai o dinheiro', subtitle: 'Gastos de ${now.year} por categoria'),
          AppCard(child: _CategoryBreakdown(entries.where((e) => e.date.year == now.year).toList())),

          // ------------------------------------------------ frota
          if (v == null && store.vehicles.length > 1) ...[
            SectionTitle('Sua frota', subtitle: 'Gasto total por veículo'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < store.vehicles.length; i++) ...[
                  if (i > 0) const Divider(indent: 70),
                  _VehicleRow(store.vehicles[i]),
                ],
              ]),
            ),
          ],

          // ------------------------------------------------ atividade
          SectionTitle('Atividade recente',
              trailing: TextButton(
                  onPressed: () => HomeShell.goTo(context, HomeShell.tabFinance), child: const Text('Ver tudo'))),
          if (entries.isEmpty)
            const AppCard(child: Text('Os lançamentos aparecerão aqui.', style: TextStyle(color: AppColors.muted)))
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < min(entries.length, 5); i++) ...[
                  if (i > 0) const Divider(indent: 70),
                  EntryTile(entries[i]),
                ],
              ]),
            ),
        ]),
      ),
    ]);
  }

  /// Custo por km rodado: gastos divididos pelos km percorridos entre o
  /// primeiro registro com odômetro e a quilometragem atual.
  static double? _costPerKm() {
    final ids = store.activeVehicleId == null ? store.vehicles.map((v) => v.id) : [store.activeVehicleId!];
    double spent = 0, kmRun = 0;
    for (final id in ids) {
      final odos = [
        ...store.maintenances.where((m) => m.vehicleId == id && m.odometer > 0).map((m) => m.odometer),
        ...store.fuels.where((f) => f.vehicleId == id && f.odometer > 0).map((f) => f.odometer),
      ];
      if (odos.isEmpty) continue;
      final run = store.odometerOf(id) - odos.reduce(min);
      if (run <= 0) continue;
      kmRun += run;
      spent += store.entries(onlyActiveVehicle: false).where((e) => e.vehicleId == id).fold(0.0, (a, e) => a + e.amount);
    }
    return kmRun > 0 ? spent / kmRun : null;
  }
}

// ==================================================================== cabeçalho

class _Header extends StatelessWidget {
  final double thisMonth, lastMonth, year, total;
  final double? costKm;
  const _Header({required this.thisMonth, required this.lastMonth, required this.year, required this.total, this.costKm});

  @override
  Widget build(BuildContext context) {
    final v = store.activeVehicle;
    final diff = lastMonth == 0 ? null : (thisMonth - lastMonth) / lastMonth * 100;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF2F5FD6), AppColors.navy2, AppColors.navy],
          stops: [0, .5, 1],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/icon.png', width: 38, height: 38)),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Meu Auto',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -.3)),
              Text('Painel de controle', style: TextStyle(color: Color(0xFFB8C6E3), fontSize: 12)),
            ]),
          ),
          const NotificationBell(color: Colors.white),
          Material(
            color: Colors.white.withValues(alpha: .12),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => pickVehicleSheet(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.directions_car_filled_rounded, color: Colors.white, size: 17),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(v?.name ?? 'Todos',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 18),
                ]),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        Text('Gasto em ${monthName(DateTime.now())}',
            style: const TextStyle(color: Color(0xFFB8C6E3), fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(money(thisMonth),
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.2)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (diff != null) ...[
              Icon(diff > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  size: 16, color: diff > 0 ? const Color(0xFFFFB4B4) : const Color(0xFF7FE3B9)),
              const SizedBox(width: 5),
            ],
            Text(
              diff == null
                  ? 'Mês passado: ${money(lastMonth)}'
                  : '${diff.abs().toStringAsFixed(0)}% ${diff > 0 ? 'acima' : 'abaixo'} do mês passado',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            _HeaderStat('Em ${DateTime.now().year}', money(year)),
            _divider(),
            _HeaderStat('Total gasto', money(total)),
            _divider(),
            _HeaderStat('Custo/km', costKm == null ? '—' : money(costKm!)),
          ]),
        ),
      ]),
    );
  }

  Widget _divider() => Container(width: 1, height: 30, color: Colors.white24);
}

class _HeaderStat extends StatelessWidget {
  final String label, value;
  const _HeaderStat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label,
                  maxLines: 1, style: const TextStyle(color: Color(0xFFB8C6E3), fontSize: 11, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );
}

// ==================================================================== blocos

class _Onboarding extends StatelessWidget {
  const _Onboarding();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              IconBadge(Icons.rocket_launch_rounded),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Comece por aqui', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('Cadastre seu veículo ou traga os dados do app antigo.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VehicleForm())),
                  child: const Text('Cadastrar veículo'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                  onPressed: () => HomeShell.goTo(context, HomeShell.tabMore),
                  child: const Text('Restaurar backup'),
                ),
              ),
            ]),
          ]),
        ),
      );
}

class _OkCard extends StatelessWidget {
  final String text;
  const _OkCard(this.text);
  @override
  Widget build(BuildContext context) => AppCard(
        child: Row(children: [
          const IconBadge(Icons.check_rounded, tone: Tone.green),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Tudo em dia', style: TextStyle(fontWeight: FontWeight.w800)),
              Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ]),
          ),
        ]),
      );
}

class _WarrantyPanel extends StatelessWidget {
  final List<Warranty> open;
  const _WarrantyPanel(this.open);

  @override
  Widget build(BuildContext context) {
    if (open.isEmpty) {
      return AppCard(
        onTap: () => openMaintenanceForm(context),
        child: const Row(children: [
          IconBadge(Icons.verified_user_rounded, tone: Tone.violet),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Nenhuma garantia ativa', style: TextStyle(fontWeight: FontWeight.w800)),
              Text('Ao registrar um serviço, informe a garantia da oficina e das peças. Toque para registrar.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
        ]),
      );
    }
    final list = [...open]..sort((a, b) => (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999));
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < min(list.length, 4); i++) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          _WarrantyRow(list[i]),
        ],
        if (list.length > 4)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextButton(
              onPressed: () => HomeShell.goTo(context, HomeShell.tabWarranty),
              child: Text('+ ${list.length - 4} garantia(s)'),
            ),
          ),
      ]),
    );
  }
}

class _WarrantyRow extends StatelessWidget {
  final Warranty w;
  const _WarrantyRow(this.w);

  @override
  Widget build(BuildContext context) {
    final tone = w.soon ? Tone.amber : Tone.green;
    double? progress;
    if (w.endDate != null) {
      final totalDays = w.endDate!.difference(w.maintenance.date).inDays;
      if (totalDays > 0) {
        progress = (DateTime.now().difference(w.maintenance.date).inDays / totalDays).clamp(0, 1).toDouble();
      }
    }
    return InkWell(
      onTap: () => openMaintenanceForm(context, w.maintenance),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(children: [
          // contagem regressiva
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                    w.daysLeft != null
                        ? '${w.daysLeft}'
                        : (w.kmLeft! >= 1000
                            ? '${(w.kmLeft! / 1000).toStringAsFixed(1).replaceAll('.', ',')} mil'
                            : '${w.kmLeft!.round()}'),
                    style: TextStyle(color: tone.fg, fontWeight: FontWeight.w900, fontSize: 18, height: 1)),
              ),
              const SizedBox(height: 2),
              Text(w.daysLeft == null ? 'km' : (w.daysLeft == 1 ? 'dia' : 'dias'),
                  style: TextStyle(color: tone.fg, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.maintenance.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('${w.kindLabel} · até ${w.until}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              if (progress != null) ...[
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                      value: progress, minHeight: 5, backgroundColor: const Color(0xFFEEF1F6), color: tone.fg),
                ),
              ],
            ]),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String label, value, foot;
  final Tone? footTone;
  final VoidCallback onTap;
  const _Kpi(
      {required this.icon,
      required this.tone,
      required this.label,
      required this.value,
      required this.foot,
      this.footTone,
      required this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBadge(icon, tone: tone, size: 34),
            const SizedBox(width: 8),
            Expanded(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(label,
                        maxLines: 1,
                        style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)))),
          ]),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.8)),
          ),
          const SizedBox(height: 2),
          Text(foot,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5,
                  color: footTone?.fg ?? AppColors.muted,
                  fontWeight: footTone == null ? FontWeight.w500 : FontWeight.w700)),
        ]),
      );
}

class _AlertTile extends StatelessWidget {
  final AppAlert a;
  const _AlertTile(this.a);

  @override
  Widget build(BuildContext context) {
    final tone = switch (a.level) {
      AlertLevel.danger => Tone.red,
      AlertLevel.warning => Tone.amber,
      AlertLevel.info => Tone.violet,
    };
    final icon = switch (a.target) {
      AlertTarget.maintenance => Icons.build_rounded,
      AlertTarget.warranty => Icons.verified_user_rounded,
      AlertTarget.document => Icons.description_rounded,
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: IconBadge(icon, tone: tone),
      title: Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a.subtitle, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
        const SizedBox(height: 6),
        Pill(a.tag, tone: tone),
      ]),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () {
        switch (a.target) {
          case AlertTarget.maintenance:
            HomeShell.goTo(context, HomeShell.tabMaintenance);
          case AlertTarget.warranty:
            HomeShell.goTo(context, HomeShell.tabWarranty);
          case AlertTarget.document:
            Navigator.push(context, MaterialPageRoute(builder: (_) => const DocumentsScreen()));
        }
      },
    );
  }
}

class _MonthlyChart extends StatefulWidget {
  @override
  State<_MonthlyChart> createState() => _MonthlyChartState();
}

class _MonthlyChartState extends State<_MonthlyChart> {
  int months = 6; // 6 meses ou 12 (1 ano)

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final list = List.generate(months, (i) => DateTime(now.year, now.month - (months - 1) + i));
    final totals = list.map(store.spentInMonth).toList();
    final maxV = totals.fold<double>(0, max);
    final wide = months <= 6;
    final selector = Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 6, label: Text('6 meses')),
          ButtonSegment(value: 12, label: Text('1 ano')),
        ],
        selected: {months},
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        onSelectionChanged: (s) => setState(() => months = s.first),
      ),
    );
    if (maxV == 0) {
      return Column(children: [
        selector,
        const SizedBox(
          height: 110,
          child: Center(
              child: Text('Nenhum gasto neste período.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted))),
        ),
      ]);
    }
    // Média só dos meses em que houve gasto (meses zerados não puxam a média para baixo).
    final withSpend = totals.where((t) => t > 0).toList();
    final avg = withSpend.reduce((a, b) => a + b) / withSpend.length;
    final total = totals.fold(0.0, (a, b) => a + b);
    return Column(children: [
      selector,
      const SizedBox(height: 14),
      SizedBox(
        height: 180,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < months; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 5 : 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  SizedBox(
                    height: 14,
                    child: FittedBox(
                      child: Text(totals[i] == 0 ? '' : _compact(totals[i]),
                          style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: totals[i] / maxV),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, _) => Container(
                      height: max(4, 118 * t),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(wide ? 8 : 5),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: i == months - 1
                              ? const [Color(0xFF34D399), Color(0xFF0F9F6E)]
                              : const [Color(0xFF7BA3FF), AppColors.primary],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(wide ? monthLabel(list[i]) : monthLabel(list[i]).substring(0, 1),
                        style: TextStyle(
                            fontSize: 12,
                            color: i == months - 1 ? AppColors.ink : AppColors.muted,
                            fontWeight: i == months - 1 ? FontWeight.w800 : FontWeight.w500)),
                  ),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      const Divider(),
      const SizedBox(height: 6),
      _ChartStat(Icons.summarize_rounded, 'Total no período', money(total)),
      _ChartStat(Icons.insights_rounded, 'Média por mês', money(avg),
          sub: withSpend.length == 1 ? 'considera 1 mês com gasto' : 'considera ${withSpend.length} meses com gasto'),
    ]);
  }

  String _compact(double v) =>
      v >= 1000 ? '${(v / 1000).toStringAsFixed(1).replaceAll('.', ',')} mil' : money(v).replaceAll(',00', '');
}

class _ChartStat extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final String? sub;
  const _ChartStat(this.icon, this.label, this.value, {this.sub});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
              if (sub != null)
                Text(sub!,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );
}

class _CategoryBreakdown extends StatelessWidget {
  final List<Entry> entries;
  const _CategoryBreakdown(this.entries);

  static const _palette = [
    Color(0xFF2563EB),
    Color(0xFF0F9F6E),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEF4444),
    Color(0xFF06B6D4),
    Color(0xFF64748B),
  ];

  @override
  Widget build(BuildContext context) {
    final byCat = <String, double>{};
    for (final e in entries) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final total = byCat.values.fold(0.0, (a, b) => a + b);
    if (total == 0) {
      return const SizedBox(
        height: 70,
        child: Center(child: Text('Sem gastos neste ano ainda.', style: TextStyle(color: AppColors.muted))),
      );
    }
    final sorted = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(children: [
      // barra empilhada
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: SizedBox(
          height: 14,
          child: Row(children: [
            for (var i = 0; i < sorted.length; i++)
              Expanded(
                flex: max(1, (sorted[i].value / total * 1000).round()),
                child: Container(color: _palette[i % _palette.length]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < sorted.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: _palette[i % _palette.length], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sorted[i].key,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${(sorted[i].value / total * 100).toStringAsFixed(0)}% do total',
                    style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              ]),
            ),
            const SizedBox(width: 8),
            Text(money(sorted[i].value), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        ),
    ]);
  }
}

class _VehicleRow extends StatelessWidget {
  final Vehicle v;
  const _VehicleRow(this.v);

  @override
  Widget build(BuildContext context) {
    final spent = store.entries(onlyActiveVehicle: false).where((e) => e.vehicleId == v.id).fold(0.0, (a, e) => a + e.amount);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: const IconBadge(Icons.directions_car_filled_rounded),
      title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${v.plate.isEmpty ? 'Sem placa' : v.plate} · ${km(v.odometer)}'),
      trailing: Text(money(spent), style: const TextStyle(fontWeight: FontWeight.w800)),
      onTap: () => store.setActiveVehicle(v.id),
    );
  }
}

class EntryTile extends StatelessWidget {
  final Entry e;
  final VoidCallback? onTap;
  const EntryTile(this.e, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (e.source) {
      EntrySource.fuel => (Icons.local_gas_station_rounded, Tone.green),
      EntrySource.maintenance => (Icons.build_rounded, Tone.blue),
      EntrySource.document => (Icons.description_rounded, Tone.amber),
      EntrySource.expense => (Icons.receipt_long_rounded, Tone.violet),
    };
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: IconBadge(icon, tone: tone),
      title: Text(e.description,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text('${fmtDate(e.date)} · ${e.category}', style: const TextStyle(fontSize: 12.5)),
      trailing: Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
    );
  }
}
