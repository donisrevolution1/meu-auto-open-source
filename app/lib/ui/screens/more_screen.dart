import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/changelog.dart';
import '../../data/logic.dart';
import '../../services/notifications.dart';
import '../theme.dart';
import '../widgets.dart';
import 'documents_screen.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'partners_screen.dart';
import 'vehicles_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final records = store.maintenances.length + store.fuels.length + store.expenses.length + store.documents.length;
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Mais'), actions: const [NotificationBell()]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
        _Group('Controle', [
          _Item(Icons.analytics_rounded, Tone.blue, 'Relatórios', 'Gastos e serviços por dia, mês ou período',
              () => push(const ReportsScreen())),
          _Item(Icons.notifications_rounded, Tone.amber, 'Notificações', 'Histórico e próximos avisos',
              () => push(const NotificationsScreen())),
        ]),
        _Group('Cadastros', [
          _Item(Icons.directions_car_filled_rounded, Tone.blue, 'Meus veículos', plural(store.vehicles.length, 'veículo', 'veículos'),
              () => push(const VehiclesScreen())),
          _Item(Icons.description_rounded, Tone.amber, 'Documentos e vencimentos', 'IPVA, licenciamento, seguro',
              () => push(const DocumentsScreen())),
          _Item(Icons.storefront_rounded, Tone.green, 'Oficinas e parceiros', plural(store.partners.length, 'cadastrado', 'cadastrados'),
              () => push(const PartnersScreen())),
          _Item(Icons.list_alt_rounded, Tone.violet, 'Catálogo de serviços', 'Intervalos e garantias padrão',
              () => push(const ServicesScreen())),
        ]),
        _Group('Seus dados', [
          _Item(Icons.cloud_upload_rounded, Tone.blue, 'Exportar backup',
              store.lastBackupAt == null ? 'Nunca exportado neste aparelho' : 'Último backup em ${fmtDate(store.lastBackupAt)}',
              () => _export(context)),
          _Item(Icons.restore_rounded, Tone.blue, 'Restaurar backup', 'Inclusive do app antigo (arquivo .json)', () => _import(context)),
          _Item(Icons.table_chart_rounded, Tone.green, 'Exportar gastos (planilha)', 'Arquivo CSV para Excel', () => _csv(context)),
        ]),
        _Group('Aplicativo', [
          _Item(Icons.new_releases_rounded, Tone.violet, 'Novidades da versão', 'Versão $appVersion · o que mudou',
              () => push(const ChangelogScreen())),
          _Item(Icons.notifications_active_rounded, Tone.amber, 'Testar notificação', 'Confira se os avisos estão chegando',
              () async {
            final ok = await Notifications.instance.requestPermission();
            if (!ok) {
              if (context.mounted) showMessage(context, 'Permita as notificações nas configurações do Android.');
              return;
            }
            try {
              await Notifications.instance.showTest();
              if (context.mounted) showMessage(context, 'Notificação enviada. Confira a barra do celular.');
            } catch (e) {
              if (context.mounted) showMessage(context, 'Falha nas notificações: $e');
            }
          }),
          _Item(Icons.delete_forever_rounded, Tone.red, 'Apagar todos os dados', 'Ação permanente neste aparelho',
              () => _clear(context)),
        ]),
        const SizedBox(height: 24),
        Center(
          child: Column(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/icon.png', width: 44, height: 44)),
            const SizedBox(height: 8),
            const Text('Meu Auto', style: TextStyle(fontWeight: FontWeight.w800)),
            Text('Versão $appVersion · ${plural(records, 'registro', 'registros')} neste aparelho',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 4),
            const Text('Seus dados ficam somente no seu celular. Faça backups regularmente.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _export(BuildContext context) async {
    final json = await store.exportBackup();
    final now = DateTime.now();
    final name = 'meu-auto-backup-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';
    final f = await store.writeTempFile(name, json);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/json')], subject: 'Backup Meu Auto'));
  }

  Future<void> _csv(BuildContext context) async {
    final f = await store.writeTempFile('meu-auto-gastos.csv', store.exportCsv());
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'text/csv')], subject: 'Gastos Meu Auto'));
  }

  Future<void> _import(BuildContext context) async {
    final r = await FilePicker.pickFiles(type: FileType.any);
    final path = r.isEmpty ? null : r.first.path;
    if (path == null || !context.mounted) return;
    final raw = await File(path).readAsString();
    final Map<String, int> counts;
    try {
      counts = store.validateBackup(raw);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Arquivo inválido. Escolha o .json do backup do Meu Auto.');
      return;
    }
    if (!context.mounted) return;
    final summary = '${plural(counts['vehicles']!, 'veículo', 'veículos')}, '
        '${plural(counts['maintenances']!, 'manutenção', 'manutenções')}, '
        '${plural(counts['fuels']!, 'abastecimento', 'abastecimentos')} e '
        '${plural(counts['expenses']!, 'despesa', 'despesas')}';
    if (!await confirmDialog(context,
        title: 'Restaurar backup?',
        message: 'O arquivo tem $summary. Os dados atuais serão substituídos, '
            'mas uma cópia de segurança deles fica guardada no aparelho.',
        confirm: 'Restaurar',
        danger: false)) {
      return;
    }
    try {
      await store.importBackup(raw);
      if (context.mounted) {
        showMessage(context, 'Backup restaurado: ${plural(store.vehicles.length, 'veículo', 'veículos')}.');
      }
    } catch (_) {
      if (context.mounted) showMessage(context, 'Não foi possível ler este arquivo. Escolha o .json do backup.');
    }
  }

  Future<void> _clear(BuildContext context) async {
    if (await confirmDialog(context,
        title: 'Apagar tudo?',
        message: 'Todos os veículos, registros e anexos serão apagados deste aparelho. Exporte um backup antes.',
        confirm: 'Apagar tudo')) {
      await store.clearAll();
      if (context.mounted) showMessage(context, 'Dados apagados.');
    }
  }
}

class _Group extends StatelessWidget {
  final String title;
  final List<_Item> items;
  const _Group(this.title, this.items);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Text(title.toUpperCase(),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppColors.muted)),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(indent: 68), items[i]],
          ]),
        ),
      ]);
}

class _Item extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String title, subtitle;
  final VoidCallback onTap;
  const _Item(this.icon, this.tone, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: IconBadge(icon, tone: tone, size: 40),
        title: Text(title,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: tone == Tone.red ? tone.fg : AppColors.ink)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      );
}


class ChangelogScreen extends StatelessWidget {
  const ChangelogScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Novidades da versão')),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          itemCount: changelog.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            final e = changelog[i];
            return AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
                  if (i == 0) const Pill('Atual', tone: Tone.green),
                ]),
                const SizedBox(height: 2),
                Text(i == 0 ? 'Versão $appVersion · ${e.date}' : e.date,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 10),
                for (final item in e.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.check_circle_rounded, size: 16, color: Tone.green.fg),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item, style: const TextStyle(fontSize: 13.5, height: 1.35))),
                    ]),
                  ),
              ]),
            );
          },
        ),
      );
}
