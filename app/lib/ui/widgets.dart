import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/logic.dart';
import '../data/store.dart';
import 'theme.dart';

AppStore get store => AppStore.instance;

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, String confirm = 'Excluir', bool danger = true}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Tone.red.fg, minimumSize: const Size(0, 44)) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final double size;
  const IconBadge(this.icon, {super.key, this.tone = Tone.blue, this.size = 42});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(icon, color: tone.fg, size: size * .5),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  const Pill(this.text, {super.key, this.tone = Tone.gray});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: tone.fg, fontSize: 11.5, fontWeight: FontWeight.w800)),
      );
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? accent;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.accent});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: accent == null ? null : BoxDecoration(border: Border(left: BorderSide(color: accent!, width: 4))),
            padding: padding,
            child: child,
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -.3)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState(
      {super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconBadge(icon, size: 68),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4)),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(onPressed: onAction, icon: const Icon(Icons.add), label: Text(actionLabel!)),
          ],
        ]),
      );
}

/// Botão do topo que mostra o veículo selecionado e abre a troca de veículo.
class VehicleSwitcher extends StatelessWidget {
  const VehicleSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final v = store.activeVehicle;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: ActionChip(
        avatar: const Icon(Icons.directions_car_filled_rounded, size: 18, color: AppColors.primary),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: Text(v?.name ?? 'Todos', overflow: TextOverflow.ellipsis),
        ),
        onPressed: () => pickVehicleSheet(context),
      ),
    );
  }
}

Future<void> pickVehicleSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Visualizar dados de', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ),
          _vehicleOption(c, null, 'Todos os veículos', '${store.vehicles.length} cadastrado(s)'),
          for (final v in store.vehicles)
            _vehicleOption(c, v.id, v.label, '${v.plate.isEmpty ? 'Sem placa' : v.plate} · ${km(v.odometer)}'),
          const SizedBox(height: 12),
        ]),
      ),
    );

Widget _vehicleOption(BuildContext c, String? id, String title, String sub) {
  final selected = store.activeVehicleId == id;
  return ListTile(
    leading: IconBadge(id == null ? Icons.garage_rounded : Icons.directions_car_filled_rounded,
        tone: selected ? Tone.blue : Tone.gray, size: 40),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(sub),
    trailing: selected ? const Icon(Icons.check_circle_rounded, color: AppColors.primary) : null,
    onTap: () {
      store.setActiveVehicle(id);
      Navigator.pop(c);
    },
  );
}

// ------------------------------------------------------------------ formulários

class FormPage extends StatelessWidget {
  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final Future<void> Function() onSave;
  final VoidCallback? onDelete;
  final List<Widget> actions;
  const FormPage(
      {super.key,
      required this.title,
      required this.formKey,
      required this.children,
      required this.onSave,
      this.onDelete,
      this.actions = const []});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: Text(title),
          actions: [
            ...actions,
            if (onDelete != null)
              IconButton(
                tooltip: 'Excluir',
                icon: Icon(Icons.delete_outline_rounded, color: Tone.red.fg),
                onPressed: onDelete,
              ),
          ],
        ),
        body: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: children,
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            child: _SaveButton(onSave: onSave, formKey: formKey),
          ),
        ),
      );
}

class _SaveButton extends StatefulWidget {
  final Future<void> Function() onSave;
  final GlobalKey<FormState> formKey;
  const _SaveButton({required this.onSave, required this.formKey});
  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy
            ? null
            : () async {
                if (!(widget.formKey.currentState?.validate() ?? false)) return;
                setState(() => busy = true);
                try {
                  await widget.onSave();
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        child: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : const Text('Salvar'),
      );
}

class FormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Tone tone;
  const FormSection(this.title, {super.key, this.subtitle, required this.icon, this.tone = Tone.blue});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 22, bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: tone.fg, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (subtitle != null)
                Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.3)),
            ]),
          ),
        ]),
      );
}

class Gap extends StatelessWidget {
  final double size;
  const Gap([this.size = 14, Key? key]) : super(key: key);
  @override
  Widget build(BuildContext context) => SizedBox(height: size, width: size);
}

class TextInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool required;
  final bool number;
  final bool decimal;
  /// Campo de dinheiro: mostra "R$" e formata 1.234,56 enquanto digita.
  final bool money;
  final int maxLines;
  final String? suffix;
  final IconData? icon;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboard;

  const TextInput(this.controller, this.label,
      {super.key,
      this.hint,
      this.required = false,
      this.number = false,
      this.decimal = false,
      this.money = false,
      this.maxLines = 1,
      this.suffix,
      this.icon,
      this.capitalization = TextCapitalization.sentences,
      this.onChanged,
      this.keyboard});

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        maxLines: maxLines,
        textCapitalization: (number || money) ? TextCapitalization.none : capitalization,
        keyboardType: keyboard ??
            (money
                ? TextInputType.number
                : number
                ? TextInputType.numberWithOptions(decimal: decimal)
                : maxLines > 1
                    ? TextInputType.multiline
                    : TextInputType.text),
        inputFormatters: money
            ? [FilteringTextInputFormatter.digitsOnly, CurrencyInputFormatter()]
            : number
                ? [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]'))]
                : null,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label + (required ? ' *' : ''),
          hintText: hint,
          suffixText: suffix,
          prefixText: money ? 'R\$ ' : null,
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
          alignLabelWithHint: maxLines > 1,
        ),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null : null,
      );
}

final _moneyFmt = NumberFormat('#,##0.00', 'pt_BR');

/// Texto inicial de um campo de dinheiro: 320 -> "320,00".
String moneyText(num? v) => (v == null || v == 0) ? '' : _moneyFmt.format(v);

/// Formata enquanto digita: "150000" -> "1.500,00".
class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = _moneyFmt.format(int.parse(digits) / 100);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

double? parseNum(String s) {
  final t = s.trim();
  if (t.isEmpty) return null;
  // Aceita "1.234,56" e "1234.56".
  final normalized = t.contains(',') ? t.replaceAll('.', '').replaceAll(',', '.') : t;
  return double.tryParse(normalized);
}

String numText(num? v, {int decimals = 2}) {
  if (v == null || v == 0) return '';
  if (v == v.roundToDouble()) return v.round().toString();
  return v.toStringAsFixed(decimals).replaceAll('.', ',');
}

class DateInput extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;
  const DateInput({super.key, required this.label, required this.value, required this.onChanged, this.clearable = false});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: DateTime(1990),
            lastDate: DateTime(2100),
            locale: const Locale('pt', 'BR'),
          );
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            // Ícones compactos: a data precisa caber inteira mesmo em meia largura.
            prefixIcon: const Icon(Icons.event_rounded, size: 18),
            prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 40),
            suffixIcon: clearable && value != null
                ? IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    tooltip: 'Limpar',
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () => onChanged(null))
                : null,
            suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          // Nunca quebra linha: se faltar espaço, reduz a fonte.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value == null ? 'Selecionar' : fmtDate(value),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(color: value == null ? AppColors.muted : AppColors.ink)),
          ),
        ),
      );
}

/// Lista de opções com a possibilidade de cadastrar uma nova opção.
class OptionInput extends StatelessWidget {
  final String label;
  final String value;
  final String optionsKey;
  final List<String> defaults;
  final ValueChanged<String> onChanged;
  final IconData? icon;
  const OptionInput(
      {super.key,
      required this.label,
      required this.value,
      required this.optionsKey,
      required this.defaults,
      required this.onChanged,
      this.icon});

  static const _addNew = '__add__';

  @override
  Widget build(BuildContext context) {
    final opts = store.options(optionsKey, defaults);
    if (value.isNotEmpty && !opts.contains(value)) opts.add(value);
    return DropdownButtonFormField<String>(
      initialValue: opts.contains(value) ? value : null,
      isExpanded: true,
      borderRadius: BorderRadius.circular(14),
      decoration: InputDecoration(labelText: label, prefixIcon: icon == null ? null : Icon(icon, size: 20)),
      items: [
        for (final o in opts) DropdownMenuItem(value: o, child: Text(o)),
        const DropdownMenuItem(
          value: _addNew,
          child: Row(children: [
            Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
            SizedBox(width: 6),
            Text('Nova opção...', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          ]),
        ),
      ],
      onChanged: (v) async {
        if (v != _addNew) {
          if (v != null) onChanged(v);
          return;
        }
        final ctrl = TextEditingController();
        final name = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text('Nova opção · $label'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Digite o nome'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
              FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => Navigator.pop(c, ctrl.text),
                  child: const Text('Adicionar')),
            ],
          ),
        );
        if (name != null && name.trim().isNotEmpty) {
          await store.addOption(optionsKey, name.trim());
          onChanged(name.trim());
        } else {
          onChanged(value);
        }
      },
    );
  }
}

class VehicleInput extends StatelessWidget {
  final String? value;
  final ValueChanged<String> onChanged;
  const VehicleInput({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: store.vehicle(value) == null ? null : value,
        isExpanded: true,
        borderRadius: BorderRadius.circular(14),
        decoration: const InputDecoration(labelText: 'Veículo *', prefixIcon: Icon(Icons.directions_car_rounded, size: 20)),
        items: [
          for (final v in store.vehicles)
            DropdownMenuItem(
                value: v.id,
                child: Text('${v.name}${v.plate.isEmpty ? '' : ' · ${v.plate}'}',
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        validator: (v) => v == null ? 'Selecione o veículo' : null,
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}

class ChoiceChips extends StatelessWidget {
  final List<(String, String)> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  const ChoiceChips({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o.$2),
            selected: value == o.$1,
            showCheckmark: false,
            onSelected: (s) => onChanged(s ? o.$1 : null),
          ),
      ]);
}

/// Linha de informação usada nas telas de detalhe.
class InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const InfoRow(this.icon, this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(width: 110, child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
        ]),
      );
}
