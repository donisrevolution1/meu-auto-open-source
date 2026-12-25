import 'package:flutter/material.dart';

import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'dashboard_screen.dart';
import 'documents_screen.dart';
import 'maintenance_screen.dart';

const expenseCategories = [
  'Manutenção',
  'Combustível',
  'Impostos e taxas',
  'Seguro',
  'Multa',
  'Lavagem',
  'Estacionamento e pedágio',
  'Acessórios',
  'Outros'
];

class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gastos'),
            actions: [
              IconButton(
                tooltip: 'Relatórios',
                icon: const Icon(Icons.analytics_rounded),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen())),
              ),
              const NotificationBell(),
              const VehicleSwitcher(),
            ],
            bottom: const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              tabs: [Tab(text: 'Todos'), Tab(text: 'Abastecimentos'), Tab(text: 'Despesas')],
            ),
          ),
          body: TabBarView(children: [_AllTab(), _FuelTab(), _ExpenseTab()]),
        ),
      );
}

void openEntry(BuildContext context, Entry e) {
  switch (e.source) {
    case EntrySource.fuel:
      final f = store.fuels.where((x) => x.id == e.id).firstOrNull;
      if (f != null) Navigator.push(context, MaterialPageRoute(builder: (_) => FuelForm(fuel: f)));
    case EntrySource.expense:
      final x = store.expenses.where((x) => x.id == e.id).firstOrNull;
      if (x != null) Navigator.push(context, MaterialPageRoute(builder: (_) => ExpenseForm(expense: x)));
    case EntrySource.maintenance:
      openMaintenanceForm(context, store.maintenances.where((x) => x.id == e.id).firstOrNull);
    case EntrySource.document:
      final d = store.documents.where((x) => x.id == e.id).firstOrNull;
      if (d != null) Navigator.push(context, MaterialPageRoute(builder: (_) => DocumentForm(document: d)));
  }
}

class _Summary extends StatelessWidget {
  final List<(String, String)> items;
  const _Summary(this.items);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.navy2, AppColors.navy]),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Container(width: 1, height: 34, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 12)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(items[i].$1, style: const TextStyle(color: Color(0xFFB8C6E3), fontSize: 11.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(items[i].$2, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ],
        ]),
      );
}

Widget _groupedList(BuildContext context, List<Entry> entries) {
  final children = <Widget>[];
  String? current;
  for (final e in entries) {
    final label = '${monthLabel(e.date)} ${e.date.year}';
    if (label != current) {
      current = label;
      final total = entries
          .where((x) => x.date.year == e.date.year && x.date.month == e.date.month)
          .fold(0.0, (a, x) => a + x.amount);
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Row(children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.muted)),
          const Spacer(),
          Text(money(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.muted)),
        ]),
      ));
    }
    children.add(Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Card(clipBehavior: Clip.antiAlias, child: EntryTile(e, onTap: () => openEntry(context, e))),
    ));
  }
  children.add(const SizedBox(height: 100));
  return Column(children: children);
}

class _AllTab extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  _AllTab();
  @override
  Widget build(BuildContext context) {
    final entries = store.entries();
    final now = DateTime.now();
    final total = entries.fold(0.0, (a, e) => a + e.amount);
    final year = entries.where((e) => e.date.year == now.year).fold(0.0, (a, e) => a + e.amount);
    if (entries.isEmpty) {
      return const EmptyState(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Nenhum gasto ainda',
          message: 'Manutenções, abastecimentos, despesas e documentos pagos aparecem aqui.');
    }
    return ListView(children: [
      _Summary([('Este mês', money(store.spentInMonth(now))), ('Em ${now.year}', money(year)), ('Total', money(total))]),
      _groupedList(context, entries),
    ]);
  }
}

class _FuelTab extends StatelessWidget {
  _FuelTab();
  @override
  Widget build(BuildContext context) {
    final list = store.entries().where((e) => e.source == EntrySource.fuel).toList();
    final fuels = store.fuels.where((f) => store.matches(f.vehicleId));
    final liters = fuels.fold(0.0, (a, f) => a + f.liters);
    final cons = store.averageConsumption(store.activeVehicleId);
    if (list.isEmpty) {
      return EmptyState(
          icon: Icons.local_gas_station_rounded,
          title: 'Nenhum abastecimento',
          message: 'Registre litros, preço e quilometragem para acompanhar o consumo médio.',
          actionLabel: 'Registrar abastecimento',
          onAction: () => openFuelForm(context));
    }
    return ListView(children: [
      _Summary([
        ('Litros', '${numFmt(liters, decimals: 1)} L'),
        ('Gasto', money(fuels.fold(0.0, (a, f) => a + f.total))),
        ('Consumo', cons == null ? '—' : '${numFmt(cons, decimals: 1)} km/L'),
      ]),
      if (store.activeVehicleId == null)
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text('Selecione um veículo no topo para ver o consumo médio.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
        ),
      _groupedList(context, list),
    ]);
  }
}

class _ExpenseTab extends StatefulWidget {
  _ExpenseTab();
  @override
  State<_ExpenseTab> createState() => _ExpenseTabState();
}

class _ExpenseTabState extends State<_ExpenseTab> {
  String? category;
  @override
  Widget build(BuildContext context) {
    final all = store.entries().where((e) => e.source == EntrySource.expense).toList();
    final list = all.where((e) => category == null || e.category == category).toList();
    final cats = all.map((e) => e.category).toSet().toList()..sort();
    if (all.isEmpty) {
      return EmptyState(
          icon: Icons.receipt_long_rounded,
          title: 'Nenhuma despesa',
          message: 'Lavagem, pedágio, estacionamento, multas, seguro e outros gastos.',
          actionLabel: 'Registrar despesa',
          onAction: () => openExpenseForm(context));
    }
    return ListView(children: [
      _Summary([('Despesas', '${list.length}'), ('Total', money(list.fold(0.0, (a, e) => a + e.amount)))]),
      if (cats.length > 1)
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), children: [
            for (final c in [null, ...cats])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(c ?? 'Todas'),
                  selected: category == c,
                  onSelected: (_) => setState(() => category = c),
                ),
              ),
          ]),
        ),
      _groupedList(context, list),
    ]);
  }
}

void openFuelForm(BuildContext context) {
  if (store.vehicles.isEmpty) return showMessage(context, 'Cadastre um veículo primeiro.');
  Navigator.push(context, MaterialPageRoute(builder: (_) => const FuelForm()));
}

void openExpenseForm(BuildContext context) {
  if (store.vehicles.isEmpty) return showMessage(context, 'Cadastre um veículo primeiro.');
  Navigator.push(context, MaterialPageRoute(builder: (_) => const ExpenseForm()));
}

class FuelForm extends StatefulWidget {
  final Fuel? fuel;
  const FuelForm({super.key, this.fuel});
  @override
  State<FuelForm> createState() => _FuelFormState();
}

class _FuelFormState extends State<FuelForm> {
  final key = GlobalKey<FormState>();
  late final f = widget.fuel;
  late String vehicleId = f?.vehicleId ?? store.activeVehicleId ?? store.vehicles.first.id;
  late DateTime date = f?.date ?? DateTime.now();
  late String fuelType = f?.fuelType ?? 'Gasolina';
  late bool fullTank = f?.fullTank ?? true;
  late final odometer = TextEditingController(text: f == null ? '' : f!.odometer.round().toString());
  late final liters = TextEditingController(text: numText(f?.liters));
  late final price = TextEditingController(text: numText(f?.pricePerLiter, decimals: 3));
  late final total = TextEditingController(text: moneyText(f?.total));

  void _recalc() {
    final l = parseNum(liters.text), p = parseNum(price.text);
    if (l != null && p != null) total.text = moneyText(l * p);
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: f == null ? 'Novo abastecimento' : 'Editar abastecimento',
        formKey: key,
        onDelete: f == null
            ? null
            : () async {
                if (await confirmDialog(context, title: 'Excluir abastecimento?', message: 'Esta ação não pode ser desfeita.')) {
                  await store.deleteFuel(f!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          final l = parseNum(liters.text) ?? 0, p = parseNum(price.text) ?? 0;
          await store.saveFuel(Fuel(
            id: f?.id ?? newId(),
            vehicleId: vehicleId,
            date: date,
            odometer: parseNum(odometer.text) ?? 0,
            fuelType: fuelType,
            liters: l,
            pricePerLiter: p,
            total: parseNum(total.text) ?? l * p,
            fullTank: fullTank,
          ));
          if (context.mounted) {
            Navigator.pop(context);
            showMessage(context, 'Abastecimento salvo.');
          }
        },
        children: [
          VehicleInput(value: vehicleId, onChanged: (v) => setState(() => vehicleId = v)),
          const Gap(),
          Row(children: [
            Expanded(child: DateInput(label: 'Data', value: date, onChanged: (d) => setState(() => date = d ?? date))),
            const Gap(),
            Expanded(child: TextInput(odometer, 'Odômetro', number: true, suffix: 'km', required: true)),
          ]),
          const Gap(),
          OptionInput(
            label: 'Combustível',
            value: fuelType,
            optionsKey: 'fuelType',
            defaults: const ['Gasolina', 'Gasolina aditivada', 'Etanol', 'Diesel', 'Diesel S10', 'GNV'],
            icon: Icons.local_gas_station_rounded,
            onChanged: (s) => setState(() => fuelType = s),
          ),
          const Gap(),
          Row(children: [
            Expanded(
                child: TextInput(liters, 'Litros', number: true, decimal: true, suffix: 'L', onChanged: (_) => _recalc())),
            const Gap(),
            Expanded(
                child: TextInput(price, 'Preço por litro', number: true, decimal: true, hint: '6,09', suffix: 'R\$/L', onChanged: (_) => _recalc())),
          ]),
          const Gap(),
          TextInput(total, 'Valor total', money: true, required: true),
          const Gap(6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Completei o tanque', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Deixa o cálculo do consumo mais preciso'),
            value: fullTank,
            onChanged: (v) => setState(() => fullTank = v),
          ),
        ],
      );
}

class ExpenseForm extends StatefulWidget {
  final Expense? expense;
  const ExpenseForm({super.key, this.expense});
  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  final key = GlobalKey<FormState>();
  late final e = widget.expense;
  late String vehicleId = e?.vehicleId ?? store.activeVehicleId ?? store.vehicles.first.id;
  late DateTime date = e?.date ?? DateTime.now();
  late String category = e?.category ?? 'Outros';
  late String payment = e?.payment.isNotEmpty == true ? e!.payment : 'Pix';
  late final description = TextEditingController(text: e?.description);
  late final amount = TextEditingController(text: moneyText(e?.amount));
  late final notes = TextEditingController(text: e?.notes);

  @override
  Widget build(BuildContext context) => FormPage(
        title: e == null ? 'Nova despesa' : 'Editar despesa',
        formKey: key,
        onDelete: e == null
            ? null
            : () async {
                if (await confirmDialog(context, title: 'Excluir despesa?', message: 'Esta ação não pode ser desfeita.')) {
                  await store.deleteExpense(e!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          await store.saveExpense(Expense(
            id: e?.id ?? newId(),
            vehicleId: vehicleId,
            description: description.text.trim(),
            category: category,
            date: date,
            amount: parseNum(amount.text) ?? 0,
            payment: payment,
            notes: notes.text.trim(),
          ));
          if (context.mounted) {
            Navigator.pop(context);
            showMessage(context, 'Despesa salva.');
          }
        },
        children: [
          VehicleInput(value: vehicleId, onChanged: (v) => setState(() => vehicleId = v)),
          const Gap(),
          TextInput(description, 'Descrição', required: true, hint: 'Ex.: Lavagem completa', icon: Icons.notes_rounded),
          const Gap(),
          OptionInput(
            label: 'Categoria',
            value: category,
            optionsKey: 'expenseCategory',
            defaults: expenseCategories,
            icon: Icons.category_rounded,
            onChanged: (s) => setState(() => category = s),
          ),
          const Gap(),
          Row(children: [
            Expanded(child: TextInput(amount, 'Valor', money: true, required: true)),
            const Gap(),
            Expanded(child: DateInput(label: 'Data', value: date, onChanged: (d) => setState(() => date = d ?? date))),
          ]),
          const Gap(),
          OptionInput(
            label: 'Forma de pagamento',
            value: payment,
            optionsKey: 'paymentMethod',
            defaults: const ['Pix', 'Dinheiro', 'Débito', 'Crédito', 'Transferência', 'Boleto'],
            icon: Icons.credit_card_rounded,
            onChanged: (s) => setState(() => payment = s),
          ),
          const Gap(),
          TextInput(notes, 'Observações', maxLines: 3),
        ],
      );
}
