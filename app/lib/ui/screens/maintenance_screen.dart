import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';


import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'notifications_screen.dart';
import 'partners_screen.dart';

class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});
  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  String filter = 'all';
  String query = '';

  @override
  Widget build(BuildContext context) {
    final list = store.maintenances.where((m) => store.matches(m.vehicleId)).where((m) {
      if (query.isNotEmpty &&
          !'${m.name} ${m.parts} ${store.whoDid(m)}'.toLowerCase().contains(query)) {
        return false;
      }
      return switch (filter) {
        'due' => dueOf(m, store.odometerOf(m.vehicleId)).due,
        'warranty' => warrantiesOf(m, store.odometerOf(m.vehicleId)).any((w) => !w.expired),
        _ => true,
      };
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold(0.0, (a, m) => a + m.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Manutenções'), actions: const [NotificationBell(), VehicleSwitcher()]),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(children: [
              TextField(
                onChanged: (s) => setState(() => query = s.toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Buscar serviço, peça ou oficina',
                  prefixIcon: Icon(Icons.search_rounded),
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: ChoiceChips(
                  value: filter,
                  onChanged: (v) => setState(() => filter = v ?? 'all'),
                  options: const [('all', 'Todas'), ('due', 'A fazer'), ('warranty', 'Na garantia')],
                ),
              ),
              if (list.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12, left: 4),
                  child: Row(children: [
                    Text(plural(list.length, 'serviço', 'serviços'),
                        style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text('Total ${money(total)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                ),
            ]),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.build_rounded,
              title: filter == 'all' && query.isEmpty ? 'Nenhuma manutenção' : 'Nada encontrado',
              message: filter == 'all' && query.isEmpty
                  ? 'Registre trocas de óleo, revisões, freios e outros serviços, com a garantia da oficina.'
                  : 'Tente outro filtro ou busca.',
              actionLabel: filter == 'all' && query.isEmpty ? 'Registrar serviço' : null,
              onAction: () => openMaintenanceForm(context),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => MaintenanceCard(list[i]),
            ),
          ),
      ]),
    );
  }
}

void openMaintenanceForm(BuildContext context, [Maintenance? m]) {
  if (store.vehicles.isEmpty) {
    showMessage(context, 'Cadastre um veículo primeiro.');
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => MaintenanceForm(maintenance: m)));
}

class MaintenanceCard extends StatelessWidget {
  final Maintenance m;
  const MaintenanceCard(this.m, {super.key});

  @override
  Widget build(BuildContext context) {
    final odo = store.odometerOf(m.vehicleId);
    final due = dueOf(m, odo);
    final ws = warrantiesOf(m, odo);
    final partner = store.whoDid(m);
    final hasNext = m.nextOdo != null || m.nextDate != null;
    return AppCard(
      onTap: () => openMaintenanceForm(context, m),
      accent: due.overdue ? Tone.red.fg : (due.due ? const Color(0xFFF59E0B) : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconBadge(Icons.build_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 3),
              Text(
                [fmtDate(m.date), if (m.odometer > 0) km(m.odometer), if (store.activeVehicleId == null) store.vehicle(m.vehicleId)?.name ?? '']
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
              if (partner.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(partner, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(m.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            if (m.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.attach_file_rounded, size: 15, color: AppColors.muted),
                  Text('${m.attachments.length}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
          ]),
        ]),
        if (hasNext || ws.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (hasNext)
              Pill(
                due.overdue
                    ? 'Próxima: atrasada'
                    : 'Próxima: ${[if (m.nextOdo != null) km(m.nextOdo!), if (m.nextDate != null) fmtDate(m.nextDate)].join(' ou ')}',
                tone: due.overdue ? Tone.red : (due.due ? Tone.amber : Tone.blue),
              ),
            for (final w in ws)
              Pill(
                w.expired ? '${w.kindLabel}: garantia expirada' : '${w.kindLabel}: garantia até ${w.until}',
                tone: w.expired ? Tone.gray : (w.soon ? Tone.amber : Tone.green),
              ),
          ]),
        ],
      ]),
    );
  }
}

class MaintenanceForm extends StatefulWidget {
  final Maintenance? maintenance;
  /// Modelo para "Repetir serviço": cria um registro novo com os dados deste.
  final Maintenance? copyFrom;
  const MaintenanceForm({super.key, this.maintenance, this.copyFrom});
  @override
  State<MaintenanceForm> createState() => _MaintenanceFormState();
}

class _MaintenanceFormState extends State<MaintenanceForm> {
  final key = GlobalKey<FormState>();
  late final m = widget.maintenance;
  /// Fonte dos valores iniciais: o registro editado ou o modelo a repetir.
  late final src = widget.maintenance ?? widget.copyFrom;
  late final bool isCopy = widget.maintenance == null && widget.copyFrom != null;
  late String vehicleId = src?.vehicleId ?? store.activeVehicleId ?? store.vehicles.first.id;
  late String? serviceId = src?.serviceId;
  late String? partnerId = src?.partnerId;
  late String? professionalId = src?.professionalId;
  late DateTime date = m?.date ?? DateTime.now();
  late DateTime? nextDate = isCopy
      ? (src!.nextDate == null ? null : DateTime.now().add(src!.nextDate!.difference(src!.date)))
      : m?.nextDate;
  late final name = TextEditingController(text: src?.name);
  late final professional = TextEditingController(text: src?.professional);
  late final odometer = TextEditingController(
      text: (m?.odometer ?? store.odometerOf(vehicleId)) == 0 ? '' : (m?.odometer ?? store.odometerOf(vehicleId)).round().toString());
  late final amount = TextEditingController(text: moneyText(src?.amount));
  late final List<String> partsItems = [...?src?.partsList];
  final partInput = TextEditingController();

  void _addPart() {
    final t = partInput.text.trim();
    if (t.isEmpty) return;
    setState(() {
      partsItems.add(t);
      partInput.clear();
    });
  }

  Future<void> _editPart(int i) async {
    final controller = TextEditingController(text: partsItems[i]);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar peça ou serviço'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          decoration: const InputDecoration(hintText: 'Ex.: Pastilhas de freio Bosch'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    setState(() => partsItems[i] = result);
  }
  late final nextOdo = TextEditingController(
      text: isCopy
          ? (src!.nextOdo == null || src!.odometer <= 0
              ? ''
              : (store.odometerOf(vehicleId) + (src!.nextOdo! - src!.odometer)).round().toString())
          : m?.nextOdo?.round().toString());
  late final alertKm = TextEditingController(text: (src?.alertKm ?? 1000).round().toString());
  late final alertDays = TextEditingController(text: (src?.alertDays ?? 30).toString());
  late final wsMonths = TextEditingController(text: src?.warrantyServiceMonths?.toString());
  late final wsKm = TextEditingController(text: src?.warrantyServiceKm?.round().toString());
  late final wpMonths = TextEditingController(text: src?.warrantyPartsMonths?.toString());
  late final wpKm = TextEditingController(text: src?.warrantyPartsKm?.round().toString());
  late final wNotes = TextEditingController(text: m?.warrantyNotes);
  late final notes = TextEditingController(text: m?.notes);
  late final List<String> attachments = [...?m?.attachments];

  Future<void> _addPhoto(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 2000);
    if (x == null) return;
    final stored = await store.storeAttachment(x.path);
    setState(() => attachments.add(stored));
  }

  Future<void> _addFile() async {
    final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf']);
    if (r.isEmpty || r.first.path == null) return;
    final stored = await store.storeAttachment(r.first.path!);
    setState(() => attachments.add(stored));
  }

  Maintenance _build() => Maintenance(
        id: m?.id ?? newId(),
        vehicleId: vehicleId,
        serviceId: serviceId,
        name: name.text.trim(),
        partnerId: partnerId,
        professionalId: professionalId,
        shop: store.partner(partnerId)?.name ?? (partnerId == null ? '' : m?.shop ?? ''),
        professional: store.partner(professionalId)?.name ?? professional.text.trim(),
        date: date,
        odometer: parseNum(odometer.text) ?? 0,
        amount: parseNum(amount.text) ?? 0,
        parts: [...partsItems, if (partInput.text.trim().isNotEmpty) partInput.text.trim()].join('\n'),
        nextOdo: parseNum(nextOdo.text),
        nextDate: nextDate,
        alertKm: parseNum(alertKm.text) ?? 1000,
        alertDays: int.tryParse(alertDays.text) ?? 30,
        warrantyServiceMonths: int.tryParse(wsMonths.text),
        warrantyServiceKm: parseNum(wsKm.text),
        warrantyPartsMonths: int.tryParse(wpMonths.text),
        warrantyPartsKm: parseNum(wpKm.text),
        warrantyNotes: wNotes.text.trim(),
        notes: notes.text.trim(),
        attachments: attachments,
      );

  void _applyService(String? id) {
    final s = store.services.where((e) => e.id == id).firstOrNull;
    setState(() {
      serviceId = id;
      if (s == null) return;
      name.text = s.name;
      if (amount.text.isEmpty && s.referencePrice > 0) amount.text = moneyText(s.referencePrice);
      final odo = parseNum(odometer.text) ?? 0;
      if (s.intervalKm != null && odo > 0) nextOdo.text = (odo + s.intervalKm!).round().toString();
      if (s.intervalMonths != null) nextDate = addMonths(date, s.intervalMonths!);
      if (s.warrantyMonths != null && wsMonths.text.isEmpty) wsMonths.text = '${s.warrantyMonths}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = warrantiesOf(_build(), store.odometerOf(vehicleId));
    return FormPage(
      title: isCopy ? 'Repetir serviço' : (m == null ? 'Nova manutenção' : 'Editar manutenção'),
      formKey: key,
      onDelete: m == null
          ? null
          : () async {
              if (await confirmDialog(context, title: 'Excluir manutenção?', message: 'Esta ação não pode ser desfeita.')) {
                await store.deleteMaintenance(m!.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
      onSave: () async {
        final built = _build();
        if (dateOnly(built.date).isAfter(dateOnly(DateTime.now())) &&
            !await confirmDialog(context,
                title: 'Data no futuro?',
                message: 'A data do serviço é ${fmtDate(built.date)}, depois de hoje. Salvar mesmo assim?',
                confirm: 'Salvar',
                danger: false)) {
          return;
        }
        final currentOdo = store.odometerOf(vehicleId);
        if (m == null && built.odometer > 0 && currentOdo > 0 && built.odometer < currentOdo &&
            context.mounted &&
            !await confirmDialog(context,
                title: 'Odômetro menor?',
                message: 'Você informou ${km(built.odometer)}, menor que o odômetro atual (${km(currentOdo)}). Salvar mesmo assim?',
                confirm: 'Salvar',
                danger: false)) {
          return;
        }
        await store.saveMaintenance(built);
        if (context.mounted) {
          Navigator.pop(context);
          showMessage(context, 'Manutenção salva.');
        }
      },
      children: [
        if (m != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => MaintenanceForm(copyFrom: m))),
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text('Repetir este serviço'),
            ),
          ),
        if (isCopy)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Tone.blue.bg, borderRadius: BorderRadius.circular(14)),
            child: Text('Dados copiados de "${src!.name}" (${fmtDate(src!.date)}). Confira a data, a quilometragem e o valor.',
                style: TextStyle(color: Tone.blue.fg, fontSize: 13)),
          ),
        VehicleInput(value: vehicleId, onChanged: (v) => setState(() => vehicleId = v)),
        const Gap(),
        if (store.services.isNotEmpty) ...[
          DropdownButtonFormField<String?>(
            initialValue: store.services.any((s) => s.id == serviceId) ? serviceId : null,
            isExpanded: true,
            borderRadius: BorderRadius.circular(14),
            decoration: const InputDecoration(labelText: 'Serviço do catálogo', prefixIcon: Icon(Icons.list_alt_rounded, size: 20)),
            items: [
              const DropdownMenuItem(value: null, child: Text('Nenhum (digitar abaixo)')),
              for (final s in store.services)
              DropdownMenuItem(value: s.id, child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _applyService,
          ),
          const Gap(),
        ],
        TextInput(name, 'Serviço realizado', required: true, hint: 'Ex.: Troca de óleo e filtro', icon: Icons.build_rounded),
        const Gap(),
        PartnerPicker(
          label: 'Estabelecimento (oficina, loja...)',
          icon: Icons.storefront_rounded,
          kind: Partner.establishment,
          value: partnerId,
          options: store.establishments,
          onChanged: (v) => setState(() => partnerId = v),
        ),
        const Gap(),
        PartnerPicker(
          label: 'Profissional que executou',
          icon: Icons.engineering_rounded,
          kind: Partner.professionalKind,
          value: professionalId,
          // Quem trabalha no estabelecimento escolhido aparece primeiro.
          options: [
            ...store.professionals.where((p) => partnerId != null && p.establishmentId == partnerId),
            ...store.professionals.where((p) => partnerId == null || p.establishmentId != partnerId),
          ],
          onChanged: (v) => setState(() {
            professionalId = v;
            final pro = store.partner(v);
            if (partnerId == null && pro?.establishmentId != null) partnerId = pro!.establishmentId;
          }),
        ),
        if (professionalId == null && professional.text.isNotEmpty) ...[
          const Gap(),
          TextInput(professional, 'Profissional (texto antigo)', capitalization: TextCapitalization.words),
        ],
        const Gap(),
        DateInput(label: 'Data do serviço', value: date, onChanged: (d) => setState(() => date = d ?? date)),
        const Gap(),
        Row(children: [
          Expanded(child: TextInput(odometer, 'Odômetro', number: true, suffix: 'km', onChanged: (_) => setState(() {}))),
          const Gap(),
          Expanded(child: TextInput(amount, 'Valor total', money: true, hint: '0,00')),
        ]),
        const Gap(),
        const Text('Peças utilizadas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 8),
        if (partsItems.isNotEmpty) ...[
          Container(
            decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (var i = 0; i < partsItems.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: CircleAvatar(
                    radius: 12,
                    backgroundColor: Tone.blue.bg,
                    child: Text('${i + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Tone.blue.fg)),
                  ),
                  title: Text(partsItems[i], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  onTap: () => _editPart(i),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Editar peça',
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      onPressed: () => _editPart(i),
                    ),
                    IconButton(
                      tooltip: 'Remover peça',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => partsItems.removeAt(i)),
                    ),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 8),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: partInput,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addPart(),
              decoration: const InputDecoration(
                hintText: 'Ex.: Pastilhas de freio Bosch',
                prefixIcon: Icon(Icons.settings_suggest_rounded, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(52, 52), padding: EdgeInsets.zero),
              onPressed: _addPart,
              child: const Icon(Icons.add_rounded),
            ),
          ),
        ]),
        const FormSection('Próxima manutenção',
            subtitle: 'O app avisa quando estiver chegando, pelo que acontecer primeiro.',
            icon: Icons.event_repeat_rounded,
            tone: Tone.blue),
        TextInput(nextOdo, 'Na quilometragem', number: true, suffix: 'km', icon: Icons.speed_rounded),
        const Gap(),
        DateInput(label: 'Ou na data', value: nextDate, clearable: true, onChanged: (d) => setState(() => nextDate = d)),
        const Gap(),
        Row(children: [
          Expanded(child: TextInput(alertKm, 'Avisar antes', number: true, suffix: 'km')),
          const Gap(),
          Expanded(child: TextInput(alertDays, 'Avisar antes', number: true, suffix: 'dias')),
        ]),
        const FormSection('Garantia',
            subtitle: 'Prazo dado pela oficina ou pelo fabricante. Vale o que vencer primeiro: meses ou km.',
            icon: Icons.verified_user_rounded,
            tone: Tone.violet),
        _WarrantyInputs(
            label: 'Serviço (mão de obra)', months: wsMonths, km: wsKm, presets: const [3, 6, 12], onChanged: () => setState(() {})),
        const Gap(18),
        _WarrantyInputs(label: 'Peças', months: wpMonths, km: wpKm, presets: const [3, 6, 12, 24], onChanged: () => setState(() {})),
        const Gap(),
        TextInput(wNotes, 'Nota fiscal / condições', hint: 'Ex.: NF 12345 · apresentar a nota', icon: Icons.receipt_rounded),
        for (final w in preview) ...[const Gap(10), _WarrantyPreview(w)],
        const FormSection('Fotos e nota fiscal',
            subtitle: 'Anexe a nota fiscal, o orçamento ou fotos das peças trocadas.',
            icon: Icons.photo_camera_rounded,
            tone: Tone.green),
        if (attachments.isNotEmpty) ...[
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final a in attachments)
              _AttachmentThumb(path: a, onRemove: () => setState(() => attachments.remove(a))),
          ]),
          const Gap(),
        ],
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _addPhoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_rounded, size: 18),
              label: const Text('Tirar foto'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context,
                builder: (c) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                      leading: const Icon(Icons.photo_library_rounded),
                      title: const Text('Foto da galeria'),
                      onTap: () {
                        Navigator.pop(c);
                        _addPhoto(ImageSource.gallery);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.picture_as_pdf_rounded),
                      title: const Text('Arquivo (PDF ou imagem)'),
                      onTap: () {
                        Navigator.pop(c);
                        _addFile();
                      },
                    ),
                    const SizedBox(height: 8),
                  ]),
                ),
              ),
              icon: const Icon(Icons.attach_file_rounded, size: 18),
              label: const Text('Anexar arquivo'),
            ),
          ),
        ]),
        const Gap(22),
        TextInput(notes, 'Observações', maxLines: 3),
      ],
    );
  }
}

class _AttachmentThumb extends StatelessWidget {
  final String path;
  final VoidCallback onRemove;
  const _AttachmentThumb({required this.path, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final isPdf = path.toLowerCase().endsWith('.pdf');
    final exists = File(path).existsSync();
    return Stack(clipBehavior: Clip.none, children: [
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: exists ? () => OpenFilex.open(path) : null,
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: Tone.gray.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: isPdf || !exists
              ? Icon(isPdf ? Icons.picture_as_pdf_rounded : Icons.broken_image_rounded, color: Tone.red.fg, size: 34)
              : Image.file(File(path), fit: BoxFit.cover, cacheWidth: 200),
        ),
      ),
      Positioned(
        top: -8,
        right: -8,
        child: Material(
          color: AppColors.navy,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onRemove,
            child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 14, color: Colors.white)),
          ),
        ),
      ),
    ]);
  }
}

class _WarrantyInputs extends StatelessWidget {
  final String label;
  final TextEditingController months, km;
  final List<int> presets;
  final VoidCallback onChanged;
  const _WarrantyInputs(
      {required this.label, required this.months, required this.km, required this.presets, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextInput(months, 'Meses', number: true, onChanged: (_) => onChanged())),
          const Gap(),
          Expanded(child: TextInput(km, 'Ou km rodados', number: true, onChanged: (_) => onChanged())),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (final p in presets)
            ChoiceChip(
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              label: Text(p % 12 == 0 ? '${p ~/ 12} ano${p > 12 ? 's' : ''}' : '$p meses'),
              selected: months.text == '$p',
              onSelected: (s) {
                months.text = s ? '$p' : '';
                onChanged();
              },
            ),
        ]),
      ]);
}

class _WarrantyPreview extends StatelessWidget {
  final Warranty w;
  const _WarrantyPreview(this.w);

  @override
  Widget build(BuildContext context) {
    final tone = w.expired ? Tone.gray : (w.soon ? Tone.amber : Tone.green);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(w.expired ? Icons.gpp_bad_rounded : Icons.verified_user_rounded, color: tone.fg),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${w.kindLabel}: coberto até ${w.until}', style: TextStyle(fontWeight: FontWeight.w800, color: tone.fg)),
            Text(w.expired ? 'Esta garantia já expirou.' : '${w.remaining[0].toUpperCase()}${w.remaining.substring(1)}. Você será avisado antes.',
                style: TextStyle(color: tone.fg, fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }
}


/// Lista de parceiros já cadastrados + opção de cadastrar um novo na hora.
class PartnerPicker extends StatelessWidget {
  final String label;
  final IconData icon;
  final String kind;
  final String? value;
  final List<Partner> options;
  final ValueChanged<String?> onChanged;
  const PartnerPicker(
      {super.key,
      required this.label,
      required this.icon,
      required this.kind,
      required this.value,
      required this.options,
      required this.onChanged});

  static const _new = '__novo__';

  @override
  Widget build(BuildContext context) {
    final valid = options.any((p) => p.id == value) ? value : null;
    return DropdownButtonFormField<String?>(
      // A chave força atualizar a seleção quando o valor muda por código.
      key: ValueKey('$kind-$valid-${options.length}'),
      initialValue: valid,
      isExpanded: true,
      borderRadius: BorderRadius.circular(14),
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20)),
      items: [
        const DropdownMenuItem(value: null, child: Text('Não informado')),
        for (final p in options)
          DropdownMenuItem(
            value: p.id,
            child: Text(
              p.specialty.isEmpty ? p.name : '${p.name} · ${p.specialty}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        DropdownMenuItem(
          value: _new,
          child: Row(children: [
            const Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(kind == Partner.professionalKind ? 'Cadastrar novo profissional' : 'Cadastrar novo estabelecimento',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          ]),
        ),
      ],
      onChanged: (v) async {
        if (v != _new) return onChanged(v);
        final id = await openPartnerForm(context, kind: kind);
        onChanged(id ?? value);
      },
    );
  }
}
