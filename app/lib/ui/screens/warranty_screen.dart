import 'package:flutter/material.dart';

import '../../data/logic.dart';
import '../theme.dart';
import '../widgets.dart';
import 'notifications_screen.dart';
import 'maintenance_screen.dart';

class WarrantyScreen extends StatefulWidget {
  const WarrantyScreen({super.key});
  @override
  State<WarrantyScreen> createState() => _WarrantyScreenState();
}

class _WarrantyScreenState extends State<WarrantyScreen> {
  String filter = 'open';

  @override
  Widget build(BuildContext context) {
    final all = store.warranties();
    final active = all.where((w) => !w.expired).length;
    final soon = all.where((w) => w.soon).length;
    final expired = all.where((w) => w.expired).length;
    const order = {WarrantyStatus.soon: 0, WarrantyStatus.active: 1, WarrantyStatus.expired: 2};
    final list = all.where((w) => switch (filter) {
          'open' => !w.expired,
          'soon' => w.soon,
          'expired' => w.expired,
          _ => true,
        }).toList()
      ..sort((a, b) {
        final s = order[a.status]!.compareTo(order[b.status]!);
        return s != 0 ? s : (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999);
      });

    return Scaffold(
      appBar: AppBar(title: const Text('Garantias'), actions: const [NotificationBell(), VehicleSwitcher()]),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Column(children: [
              Row(children: [
                _Counter('Ativas', active, Tone.green, Icons.verified_user_rounded),
                const SizedBox(width: 10),
                _Counter('Vencendo', soon, Tone.amber, Icons.schedule_rounded),
                const SizedBox(width: 10),
                _Counter('Expiradas', expired, Tone.gray, Icons.history_rounded),
              ]),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: ChoiceChips(
                  value: filter,
                  onChanged: (v) => setState(() => filter = v ?? 'open'),
                  options: const [('open', 'Válidas'), ('soon', 'Vencendo'), ('expired', 'Expiradas'), ('all', 'Todas')],
                ),
              ),
            ]),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.verified_user_rounded,
              title: all.isEmpty ? 'Nenhuma garantia registrada' : 'Nenhuma garantia nesta lista',
              message: all.isEmpty
                  ? 'Ao registrar uma manutenção, informe a garantia do serviço e das peças. O app avisa antes de vencer.'
                  : 'Escolha outro filtro para ver as demais.',
              actionLabel: all.isEmpty ? 'Registrar serviço com garantia' : null,
              onAction: () => openMaintenanceForm(context),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _WarrantyCard(list[i]),
            ),
          ),
      ]),
    );
  }
}

class _Counter extends StatelessWidget {
  final String label;
  final int value;
  final Tone tone;
  final IconData icon;
  const _Counter(this.label, this.value, this.tone, this.icon);

  @override
  Widget build(BuildContext context) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconBadge(icon, tone: tone, size: 30),
            const SizedBox(height: 10),
            Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class _WarrantyCard extends StatelessWidget {
  final Warranty w;
  const _WarrantyCard(this.w);

  @override
  Widget build(BuildContext context) {
    final m = w.maintenance;
    final tone = switch (w.status) {
      WarrantyStatus.soon => Tone.amber,
      WarrantyStatus.active => Tone.green,
      WarrantyStatus.expired => Tone.gray,
    };
    final status = switch (w.status) {
      WarrantyStatus.soon => 'Vence em breve',
      WarrantyStatus.active => 'Ativa',
      WarrantyStatus.expired => 'Expirada',
    };
    // Progresso do prazo (por data), para a barra.
    double? progress;
    if (w.endDate != null) {
      final total = w.endDate!.difference(m.date).inDays;
      final used = DateTime.now().difference(m.date).inDays;
      if (total > 0) progress = (used / total).clamp(0, 1).toDouble();
    }
    return AppCard(
      onTap: () => openMaintenanceForm(context, m),
      accent: w.soon ? const Color(0xFFF59E0B) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(w.kind == WarrantyKind.parts ? Icons.settings_suggest_rounded : Icons.handyman_rounded,
              tone: w.expired ? Tone.gray : Tone.violet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Pill(status, tone: tone),
                Text('Garantia de ${w.kindLabel.toLowerCase()}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Info('Válida até', w.until)),
          Expanded(child: _Info('Situação', w.remaining.isEmpty ? '—' : w.remaining[0].toUpperCase() + w.remaining.substring(1))),
        ]),
        if (progress != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFFEEF1F6),
              color: tone.fg,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          [
            'Feito em ${fmtDate(m.date)}',
            if (store.whoDid(m).isNotEmpty) store.whoDid(m),
            if (store.activeVehicleId == null) store.vehicleLabel(m.vehicleId),
          ].join(' · '),
          style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
        ),
        if (w.kind == WarrantyKind.parts && m.parts.isNotEmpty)
          Text('Peças: ${m.partsList.join(', ')}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
        if (m.warrantyNotes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              const Icon(Icons.receipt_rounded, size: 15, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(m.warrantyNotes, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
            ]),
          ),
      ]),
    );
  }
}

class _Info extends StatelessWidget {
  final String label, value;
  const _Info(this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
      ]);
}
