import 'package:flutter/material.dart';

import '../../data/logic.dart';
import '../../services/notifications.dart';
import '../theme.dart';
import '../widgets.dart';

/// Sininho do topo: mostra quantas notificações ainda não foram vistas.
class NotificationBell extends StatelessWidget {
  final Color? color;
  const NotificationBell({super.key, this.color});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Notifications.instance,
        builder: (context, _) {
          final n = Notifications.instance.unreadCount;
          return IconButton(
            tooltip: 'Notificações',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
            icon: Badge(
              isLabelVisible: n > 0,
              label: Text(n > 99 ? '99+' : '$n'),
              child: Icon(n > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: color),
            ),
          );
        },
      );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final Set<String> unreadAtOpen;

  @override
  void initState() {
    super.initState();
    final n = Notifications.instance;
    unreadAtOpen = n.history.where(n.isUnread).map((e) => e.key).toSet();
    // Ao abrir, marca tudo como visto (o destaque continua visível nesta visita).
    WidgetsBinding.instance.addPostFrameCallback((_) => n.markAllSeen());
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: ListenableBuilder(
          listenable: Notifications.instance,
          builder: (context, _) {
            final n = Notifications.instance;
            final history = n.history;
            final upcoming = n.upcoming;
            return Scaffold(
              appBar: AppBar(
                title: const Text('Notificações'),
                actions: [
                  if (history.isNotEmpty)
                    IconButton(
                      tooltip: 'Limpar histórico',
                      icon: const Icon(Icons.delete_sweep_rounded),
                      onPressed: () async {
                        if (await confirmDialog(context,
                            title: 'Limpar histórico?', message: 'Os próximos avisos continuam agendados.', confirm: 'Limpar')) {
                          await n.clearHistory();
                        }
                      },
                    ),
                ],
                bottom: TabBar(
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  tabs: [Tab(text: 'Recebidas (${history.length})'), Tab(text: 'Próximos (${upcoming.map((e) => e.group.isEmpty ? e.body : e.group).toSet().length})')],
                ),
              ),
              body: TabBarView(children: [
                history.isEmpty
                    ? const Center(
                        child: EmptyState(
                            icon: Icons.notifications_none_rounded,
                            title: 'Nenhuma notificação ainda',
                            message: 'Os avisos de garantias, manutenções e documentos aparecem aqui quando chegarem.'))
                    : _List(history, highlight: unreadAtOpen),
                upcoming.isEmpty
                    ? const Center(
                        child: EmptyState(
                            icon: Icons.event_available_rounded,
                            title: 'Nenhum aviso agendado',
                            message: 'Cadastre garantias, próximas manutenções ou documentos com vencimento.'))
                    : _Upcoming(upcoming),
              ]),
            );
          },
        ),
      );
}

class _List extends StatelessWidget {
  final List<NotificationRecord> items;
  final Set<String> highlight;
  final bool future;
  const _List(this.items, {this.highlight = const {}, this.future = false});

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final r = items[i];
          final t = r.title.toLowerCase();
          final (icon, tone) = t.contains('garantia')
              ? (Icons.verified_user_rounded, Tone.violet)
              : t.contains('documento')
                  ? (Icons.description_rounded, Tone.amber)
                  : t.contains('manuten')
                      ? (Icons.build_rounded, Tone.blue)
                      : (Icons.notifications_rounded, Tone.green);
          final isNew = highlight.contains(r.key);
          final days = daysUntil(r.time);
          final when = future
              ? '${fmtDate(r.time)} às 9h · ${days == 0 ? 'hoje' : days == 1 ? 'amanhã' : 'em $days dias'}'
              : '${fmtDate(r.time)} ${r.time.hour.toString().padLeft(2, '0')}:${r.time.minute.toString().padLeft(2, '0')}';
          return AppCard(
            accent: isNew ? AppColors.primary : null,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconBadge(icon, tone: future ? Tone.gray : tone, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                    if (isNew) const Pill('Nova', tone: Tone.blue),
                  ]),
                  const SizedBox(height: 2),
                  Text(r.body, style: const TextStyle(fontSize: 13, height: 1.35)),
                  const SizedBox(height: 4),
                  Text(when, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
            ]),
          );
        },
      );
}


/// Próximos avisos agrupados: um cartão por serviço/garantia/documento,
/// com as datas dos lembretes dentro.
class _Upcoming extends StatelessWidget {
  final List<NotificationRecord> items;
  const _Upcoming(this.items);

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<NotificationRecord>>{};
    for (final r in items) {
      groups.putIfAbsent(r.group.isEmpty ? r.body : r.group, () => []).add(r);
    }
    final keys = groups.keys.toList()
      ..sort((a, b) => groups[a]!.first.time.compareTo(groups[b]!.first.time));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(
          'Lembretes gerados a partir dos seus cadastros. Cada serviço pode ter mais de um lembrete '
          '(ex.: 30 dias antes, 5 dias antes e no dia).',
          style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
        ),
      ),
      for (final k in keys) ...[
        _GroupCard(k, groups[k]!),
        const SizedBox(height: 10),
      ],
    ]);
  }
}

class _GroupCard extends StatelessWidget {
  final String group;
  final List<NotificationRecord> items;
  const _GroupCard(this.group, this.items);

  @override
  Widget build(BuildContext context) {
    final parts = group.split(' · ');
    final title = parts.first;
    final sub = parts.length > 1 ? parts.sublist(1).join(' · ') : '';
    final low = sub.toLowerCase();
    final (icon, tone) = low.contains('garantia')
        ? (Icons.verified_user_rounded, Tone.violet)
        : low.contains('documento')
            ? (Icons.description_rounded, Tone.amber)
            : (Icons.build_rounded, Tone.blue);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(icon, tone: tone, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (sub.isNotEmpty) Text(sub, style: TextStyle(color: tone.fg, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        for (final r in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              const Icon(Icons.notifications_none_rounded, size: 17, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fmtDate(r.time), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  Text(r.when.isEmpty ? 'Lembrete' : r.when, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 8),
              Text(_inDays(r.time), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
      ]),
    );
  }

  static String _inDays(DateTime t) {
    final d = daysUntil(t);
    return d == 0 ? 'hoje' : d == 1 ? 'amanhã' : 'em $d dias';
  }
}
