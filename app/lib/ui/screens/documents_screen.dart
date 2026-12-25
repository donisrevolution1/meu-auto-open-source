import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';

class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final list = store.documents.where((d) => store.matches(d.vehicleId)).toList()
            ..sort((a, b) {
              if (a.isPaid != b.isPaid) return a.isPaid ? 1 : -1;
              return (a.dueDate ?? DateTime(2100)).compareTo(b.dueDate ?? DateTime(2100));
            });
          return Scaffold(
            appBar: AppBar(title: const Text('Documentos'), actions: const [VehicleSwitcher()]),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => openDocumentForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Documento'),
            ),
            body: list.isEmpty
                ? const Center(
                    child: EmptyState(
                        icon: Icons.description_rounded,
                        title: 'Nenhum documento',
                        message: 'Controle IPVA, licenciamento, seguro e outros vencimentos. O app avisa antes de vencer.'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _DocCard(list[i]),
                  ),
          );
        },
      );
}

void openDocumentForm(BuildContext context, [VehicleDocument? d]) {
  if (store.vehicles.isEmpty) return showMessage(context, 'Cadastre um veículo primeiro.');
  Navigator.push(context, MaterialPageRoute(builder: (_) => DocumentForm(document: d)));
}

class _DocCard extends StatelessWidget {
  final VehicleDocument d;
  const _DocCard(this.d);

  @override
  Widget build(BuildContext context) {
    final days = d.dueDate == null ? null : daysUntil(d.dueDate!);
    final (status, tone) = d.isPaid
        ? ('Pago', Tone.green)
        : days == null
            ? ('Sem data', Tone.gray)
            : days < 0
                ? ('Vencido', Tone.red)
                : days <= 30
                    ? ('Vence em breve', Tone.amber)
                    : ('Em dia', Tone.blue);
    return AppCard(
      onTap: () => openDocumentForm(context, d),
      accent: !d.isPaid && days != null && days < 0 ? Tone.red.fg : null,
      child: Row(children: [
        IconBadge(Icons.description_rounded, tone: tone),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              d.isPaid
                  ? 'Pago em ${fmtDate(d.paidDate)}'
                  : d.dueDate == null
                      ? d.type
                      : 'Vence ${fmtDate(d.dueDate)} · ${daysText(days!)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Pill(status, tone: tone),
              if (d.attachmentPath.isNotEmpty) ...[
                const SizedBox(width: 6),
                const Icon(Icons.attach_file_rounded, size: 16, color: AppColors.muted),
              ],
            ]),
          ]),
        ),
        if (d.amount > 0) Text(money(d.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

class DocumentForm extends StatefulWidget {
  final VehicleDocument? document;
  const DocumentForm({super.key, this.document});
  @override
  State<DocumentForm> createState() => _DocumentFormState();
}

class _DocumentFormState extends State<DocumentForm> {
  final key = GlobalKey<FormState>();
  late final d = widget.document;
  late String vehicleId = d?.vehicleId ?? store.activeVehicleId ?? store.vehicles.first.id;
  late String type = d?.type ?? 'IPVA';
  late DateTime? dueDate = d?.dueDate ?? DateTime.now();
  late DateTime? paidDate = d?.paidDate;
  late String attachmentPath = d?.attachmentPath ?? '';
  late String attachmentType = d?.attachmentType ?? '';
  late final name = TextEditingController(text: d?.name);
  late final amount = TextEditingController(text: moneyText(d?.amount));
  late final notes = TextEditingController(text: d?.notes);

  Future<void> _pick() async {
    final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf']);
    final path = r.isEmpty ? null : r.first.path;
    if (path == null) return;
    final stored = await store.storeAttachment(path);
    setState(() {
      attachmentPath = stored;
      attachmentType = path.toLowerCase().endsWith('.pdf') ? 'application/pdf' : 'image/jpeg';
    });
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: d == null ? 'Novo documento' : 'Editar documento',
        formKey: key,
        onDelete: d == null
            ? null
            : () async {
                if (await confirmDialog(context, title: 'Excluir documento?', message: 'O anexo também será apagado.')) {
                  await store.deleteDocument(d!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          await store.saveDocument(VehicleDocument(
            id: d?.id ?? newId(),
            vehicleId: vehicleId,
            name: name.text.trim(),
            type: type,
            dueDate: dueDate,
            amount: parseNum(amount.text) ?? 0,
            paidDate: paidDate,
            attachmentPath: attachmentPath,
            attachmentType: attachmentType,
            notes: notes.text.trim(),
          ));
          if (context.mounted) {
            Navigator.pop(context);
            showMessage(context, 'Documento salvo.');
          }
        },
        children: [
          VehicleInput(value: vehicleId, onChanged: (v) => setState(() => vehicleId = v)),
          const Gap(),
          OptionInput(
            label: 'Tipo',
            value: type,
            optionsKey: 'documentType',
            defaults: const ['IPVA', 'Licenciamento', 'Seguro', 'Multa', 'Inspeção', 'CNH', 'Outro'],
            icon: Icons.folder_rounded,
            onChanged: (s) => setState(() {
              type = s;
              if (name.text.isEmpty) name.text = '$s ${DateTime.now().year}';
            }),
          ),
          const Gap(),
          TextInput(name, 'Nome', required: true, hint: 'Ex.: IPVA 2027', icon: Icons.description_rounded),
          const Gap(),
          DateInput(label: 'Vencimento', value: dueDate, clearable: true, onChanged: (v) => setState(() => dueDate = v)),
          const Gap(),
          TextInput(amount, 'Valor', money: true),
          const Gap(6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Já foi pago', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(paidDate == null ? 'Você receberá avisos antes do vencimento' : 'Pago em ${fmtDate(paidDate)}'),
            value: paidDate != null,
            onChanged: (v) => setState(() => paidDate = v ? DateTime.now() : null),
          ),
          if (paidDate != null) ...[
            DateInput(label: 'Data do pagamento', value: paidDate, onChanged: (v) => setState(() => paidDate = v ?? paidDate)),
            const Gap(),
          ],
          const Gap(6),
          if (attachmentPath.isEmpty)
            OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.attach_file_rounded),
              label: const Text('Anexar foto ou PDF do comprovante'),
            )
          else
            AppCard(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                IconBadge(attachmentType.contains('pdf') ? Icons.picture_as_pdf_rounded : Icons.image_rounded, size: 38),
                const SizedBox(width: 10),
                const Expanded(child: Text('Comprovante anexado', style: TextStyle(fontWeight: FontWeight.w700))),
                TextButton(
                  onPressed: () {
                    if (File(attachmentPath).existsSync()) OpenFilex.open(attachmentPath);
                  },
                  child: const Text('Abrir'),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => attachmentPath = ''),
                ),
              ]),
            ),
          const Gap(),
          TextInput(notes, 'Observações', maxLines: 3),
        ],
      );
}
