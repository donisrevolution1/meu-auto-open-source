import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import 'documents_screen.dart';
import 'finance_screen.dart';
import 'maintenance_screen.dart';
import 'partners_screen.dart';
import 'vehicles_screen.dart';

Future<void> showQuickAdd(BuildContext context) => showModalBottomSheet(
      context: context,
      // Altura conforme o conteúdo e com rolagem em telas baixas.
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      builder: (c) {
        void go(void Function(BuildContext) open) {
          Navigator.pop(c);
          open(context);
        }

        void push(Widget w) => go((ctx) => Navigator.push(ctx, MaterialPageRoute(builder: (_) => w)));

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
                child: Text('O que deseja registrar?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.45,
                children: [
                  _Tile(Icons.build_rounded, Tone.blue, 'Manutenção', 'Serviço e garantia', () => go(openMaintenanceForm)),
                  _Tile(Icons.local_gas_station_rounded, Tone.green, 'Abastecimento', 'Litros e preço', () => go(openFuelForm)),
                  _Tile(Icons.receipt_long_rounded, Tone.violet, 'Despesa', 'Lavagem, pedágio...', () => go(openExpenseForm)),
                  _Tile(Icons.description_rounded, Tone.amber, 'Documento', 'IPVA, seguro...', () => go(openDocumentForm)),
                  _Tile(Icons.directions_car_filled_rounded, Tone.gray, 'Veículo', 'Novo veículo', () => push(const VehicleForm())),
                  _Tile(Icons.storefront_rounded, Tone.gray, 'Parceiro', 'Oficina ou mecânico', () => push(const PartnerForm())),
                ],
              ),
            ]),
          ),
        );
      },
    );

class _Tile extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String title, subtitle;
  final VoidCallback onTap;
  const _Tile(this.icon, this.tone, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon, tone: tone, size: 38),
          const Spacer(),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      );
}
