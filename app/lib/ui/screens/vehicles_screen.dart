import 'package:flutter/material.dart';

import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';

class VehiclesScreen extends StatelessWidget {
  const VehiclesScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Meus veículos')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VehicleForm())),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Veículo'),
          ),
          body: store.vehicles.isEmpty
              ? const Center(
                  child: EmptyState(
                      icon: Icons.directions_car_rounded,
                      title: 'Nenhum veículo',
                      message: 'Cadastre seu carro, moto ou outro veículo para começar.'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: store.vehicles.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _VehicleCard(store.vehicles[i]),
                ),
        ),
      );
}

class _VehicleCard extends StatelessWidget {
  final Vehicle v;
  const _VehicleCard(this.v);

  @override
  Widget build(BuildContext context) {
    final spent = store.entries(onlyActiveVehicle: false).where((e) => e.vehicleId == v.id).fold(0.0, (a, e) => a + e.amount);
    final cons = store.averageConsumption(v.id);
    return AppCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VehicleForm(vehicle: v))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBadge(Icons.directions_car_filled_rounded, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text([if (v.year != null) '${v.year}', if (v.version.isNotEmpty) v.version, v.fuelType].join(' · '),
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ]),
          ),
          if (v.plate.isNotEmpty) _Plate(v.plate),
        ]),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 12),
        Row(children: [
          _Stat('Odômetro', km(v.odometer)),
          _Stat('Total gasto', money(spent)),
          _Stat('Consumo', cons == null ? '—' : '${numFmt(cons, decimals: 1)} km/L'),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => updateOdometerDialog(context, v),
            icon: const Icon(Icons.speed_rounded, size: 18),
            label: const Text('Atualizar quilometragem'),
          ),
        ),
      ]),
    );
  }
}

class _Plate extends StatelessWidget {
  final String plate;
  const _Plate(this.plate);
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF1F2A44), width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 74,
            color: const Color(0xFF1D4ED8),
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: const Text('BRASIL',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.w800, letterSpacing: 1)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(plate.toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1, fontFamily: 'monospace')),
          ),
        ]),
      );
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
        ]),
      );
}

Future<void> updateOdometerDialog(BuildContext context, Vehicle v) async {
  final ctrl = TextEditingController(text: v.odometer.round().toString());
  final value = await showDialog<double>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Quilometragem atual'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v.name, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 14),
        TextInput(ctrl, 'Odômetro', number: true, suffix: 'km', icon: Icons.speed_rounded),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(c, parseNum(ctrl.text)),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  if (value == null) return;
  await store.updateOdometer(v.id, value);
  if (context.mounted) showMessage(context, 'Quilometragem atualizada.');
}

class VehicleForm extends StatefulWidget {
  final Vehicle? vehicle;
  const VehicleForm({super.key, this.vehicle});
  @override
  State<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<VehicleForm> {
  final key = GlobalKey<FormState>();
  late final v = widget.vehicle;
  late final brand = TextEditingController(text: v?.brand);
  late final model = TextEditingController(text: v?.model);
  late final year = TextEditingController(text: v?.year?.toString());
  late final plate = TextEditingController(text: v?.plate);
  late final odometer = TextEditingController(text: v == null ? '' : v!.odometer.round().toString());
  late final version = TextEditingController(text: v?.version);
  late final notes = TextEditingController(text: v?.notes);
  late String fuel = v?.fuelType ?? 'Flex';

  @override
  Widget build(BuildContext context) => FormPage(
        title: v == null ? 'Novo veículo' : 'Editar veículo',
        formKey: key,
        onDelete: v == null
            ? null
            : () async {
                if (await confirmDialog(context,
                    title: 'Excluir veículo?',
                    message: 'Todos os registros deste veículo (manutenções, gastos e documentos) também serão excluídos.')) {
                  await store.deleteVehicle(v!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          await store.saveVehicle(Vehicle(
            id: v?.id ?? newId(),
            brand: brand.text.trim(),
            model: model.text.trim(),
            year: int.tryParse(year.text),
            plate: plate.text.trim().toUpperCase(),
            odometer: parseNum(odometer.text) ?? 0,
            fuelType: fuel,
            version: version.text.trim(),
            notes: notes.text.trim(),
          ));
          if (context.mounted) {
            Navigator.pop(context);
            showMessage(context, 'Veículo salvo.');
          }
        },
        children: [
          TextInput(brand, 'Marca', required: true, hint: 'Ex.: Toyota', capitalization: TextCapitalization.words),
          const Gap(),
          TextInput(model, 'Modelo', required: true, hint: 'Ex.: Corolla', capitalization: TextCapitalization.words),
          const Gap(),
          Row(children: [
            Expanded(child: TextInput(year, 'Ano', number: true)),
            const Gap(),
            Expanded(
                child: TextInput(plate, 'Placa', hint: 'ABC1D23', capitalization: TextCapitalization.characters)),
          ]),
          const Gap(),
          TextInput(odometer, 'Quilometragem atual', number: true, suffix: 'km', icon: Icons.speed_rounded),
          const Gap(),
          OptionInput(
            label: 'Combustível',
            value: fuel,
            optionsKey: 'vehicleFuel',
            defaults: const ['Flex', 'Gasolina', 'Etanol', 'Diesel', 'Elétrico', 'Híbrido', 'GNV'],
            icon: Icons.local_gas_station_rounded,
            onChanged: (s) => setState(() => fuel = s),
          ),
          const Gap(),
          TextInput(version, 'Versão', hint: 'Ex.: XEi 2.0'),
          const Gap(),
          TextInput(notes, 'Observações', maxLines: 3),
        ],
      );
}
