import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/logic.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../theme.dart';
import '../widgets.dart';

// ------------------------------------------------------------------ Parceiros

/// Abre o cadastro de parceiro e devolve o id salvo (ou null se cancelou).
Future<String?> openPartnerForm(BuildContext context, {Partner? partner, String kind = Partner.establishment}) =>
    Navigator.push<String>(context, MaterialPageRoute(builder: (_) => PartnerForm(partner: partner, kind: kind)));

class PartnersScreen extends StatelessWidget {
  final int initialTab;
  const PartnersScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: ListenableBuilder(
          listenable: AppStore.instance,
          builder: (context, _) => Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: const Text('Parceiros'),
                bottom: TabBar(
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  tabs: [
                    Tab(text: 'Estabelecimentos (${store.establishments.length})'),
                    Tab(text: 'Profissionais (${store.professionals.length})'),
                  ],
                ),
              ),
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => openPartnerForm(context,
                    kind: DefaultTabController.of(context).index == 1 ? Partner.professionalKind : Partner.establishment),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Cadastrar'),
              ),
              body: TabBarView(children: [
                _PartnerList(
                  list: store.establishments,
                  empty: const EmptyState(
                      icon: Icons.storefront_rounded,
                      title: 'Nenhum estabelecimento',
                      message: 'Oficinas, lojas de peças, postos, concessionárias e seguradoras.'),
                ),
                _PartnerList(
                  list: store.professionals,
                  empty: const EmptyState(
                      icon: Icons.engineering_rounded,
                      title: 'Nenhum profissional',
                      message: 'Mecânicos, eletricistas, funileiros e outros. Não precisa ter oficina cadastrada.'),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _PartnerList extends StatelessWidget {
  final List<Partner> list;
  final Widget empty;
  const _PartnerList({required this.list, required this.empty});

  @override
  Widget build(BuildContext context) => list.isEmpty
      ? Center(child: empty)
      : ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => _PartnerCard(list[i]),
        );
}

class _PartnerCard extends StatelessWidget {
  final Partner p;
  const _PartnerCard(this.p);

  @override
  Widget build(BuildContext context) {
    final services = store.maintenances.where((m) => m.partnerId == p.id || m.professionalId == p.id).length;
    final place = store.partner(p.establishmentId);
    final details = <String>[
      if (!p.isProfessional) p.type,
      if (p.specialty.isNotEmpty) p.specialty,
      if (p.isProfessional && place != null) 'trabalha em ${place.name}',
      if (!p.isProfessional && p.professional.isNotEmpty) p.professional,
      if (services > 0) plural(services, 'serviço', 'serviços'),
    ];
    final team = p.isProfessional ? const <Partner>[] : store.professionals.where((x) => x.establishmentId == p.id).toList();
    return AppCard(
      onTap: () => openPartnerForm(context, partner: p, kind: p.kind),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(p.isProfessional ? Icons.engineering_rounded : Icons.storefront_rounded,
              tone: p.isProfessional ? Tone.violet : Tone.blue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (details.isNotEmpty)
                Text(details.join(' · '), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
        ]),
        if (team.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in team) Pill(t.name, tone: Tone.violet),
          ]),
        ],
        if (p.phone.isNotEmpty || p.whatsapp.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            if (p.phone.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('tel:${p.phone.replaceAll(RegExp(r'[^\d+]'), '')}')),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Ligar'),
                ),
              ),
            if (p.phone.isNotEmpty && p.whatsapp.isNotEmpty) const SizedBox(width: 8),
            if (p.whatsapp.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final n = p.whatsapp.replaceAll(RegExp(r'\D'), '');
                    launchUrl(Uri.parse('https://wa.me/${n.length <= 11 ? '55$n' : n}'), mode: LaunchMode.externalApplication);
                  },
                  icon: Icon(Icons.chat_rounded, size: 18, color: Tone.green.fg),
                  label: const Text('WhatsApp'),
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}

class PartnerForm extends StatefulWidget {
  final Partner? partner;
  final String kind;
  const PartnerForm({super.key, this.partner, this.kind = Partner.establishment});
  @override
  State<PartnerForm> createState() => _PartnerFormState();
}

class _PartnerFormState extends State<PartnerForm> {
  final key = GlobalKey<FormState>();
  late final p = widget.partner;
  late String kind = p?.kind ?? widget.kind;
  late String type = p?.type ?? 'Oficina';
  late String? establishmentId = p?.establishmentId;
  late final name = TextEditingController(text: p?.name);
  late final contact = TextEditingController(text: p?.professional);
  late final document = TextEditingController(text: p?.document);
  late final phone = TextEditingController(text: p?.phone);
  late final whatsapp = TextEditingController(text: p?.whatsapp);
  late final specialty = TextEditingController(text: p?.specialty);
  late final address = TextEditingController(text: p?.address);
  late final email = TextEditingController(text: p?.email);
  late final notes = TextEditingController(text: p?.notes);

  bool get isPro => kind == Partner.professionalKind;

  @override
  Widget build(BuildContext context) => FormPage(
        title: p == null ? (isPro ? 'Novo profissional' : 'Novo estabelecimento') : (isPro ? 'Editar profissional' : 'Editar estabelecimento'),
        formKey: key,
        onDelete: p == null
            ? null
            : () async {
                if (await confirmDialog(context,
                    title: 'Excluir ${isPro ? 'profissional' : 'estabelecimento'}?',
                    message: 'As manutenções já registradas continuam salvas.')) {
                  await store.deletePartner(p!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          final id = p?.id ?? newId();
          await store.savePartner(Partner(
            id: id,
            kind: kind,
            name: name.text.trim(),
            type: isPro ? 'Profissional' : type,
            establishmentId: isPro ? establishmentId : null,
            professional: isPro ? '' : contact.text.trim(),
            document: document.text.trim(),
            phone: phone.text.trim(),
            whatsapp: whatsapp.text.trim(),
            specialty: specialty.text.trim(),
            address: address.text.trim(),
            email: email.text.trim(),
            notes: notes.text.trim(),
          ));
          if (context.mounted) {
            Navigator.pop(context, id);
            showMessage(context, isPro ? 'Profissional salvo.' : 'Estabelecimento salvo.');
          }
        },
        children: [
          if (p == null) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: Partner.establishment, label: Text('Estabelecimento'), icon: Icon(Icons.storefront_rounded)),
                ButtonSegment(value: Partner.professionalKind, label: Text('Profissional'), icon: Icon(Icons.engineering_rounded)),
              ],
              selected: {kind},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => kind = s.first),
            ),
            const Gap(18),
          ],
          if (isPro) ...[
            TextInput(name, 'Nome do profissional', required: true, icon: Icons.person_rounded,
                capitalization: TextCapitalization.words),
            const Gap(),
            TextInput(specialty, 'Especialidade', hint: 'Ex.: mecânico, eletricista, funileiro', icon: Icons.handyman_rounded),
            const Gap(),
            DropdownButtonFormField<String?>(
              initialValue: store.partner(establishmentId) == null ? null : establishmentId,
              isExpanded: true,
              borderRadius: BorderRadius.circular(14),
              decoration: const InputDecoration(
                  labelText: 'Trabalha em (opcional)', prefixIcon: Icon(Icons.storefront_rounded, size: 20)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Autônomo / não informado')),
                for (final e in store.establishments) DropdownMenuItem(value: e.id, child: Text(e.name)),
              ],
              onChanged: (v) => setState(() => establishmentId = v),
            ),
          ] else ...[
            TextInput(name, 'Nome do estabelecimento', required: true, icon: Icons.storefront_rounded,
                capitalization: TextCapitalization.words),
            const Gap(),
            OptionInput(
              label: 'Tipo',
              value: type == 'Profissional' ? 'Oficina' : type,
              optionsKey: 'partnerType',
              defaults: const ['Oficina', 'Loja de peças', 'Auto elétrica', 'Funilaria', 'Posto', 'Concessionária', 'Seguradora', 'Outro'],
              icon: Icons.category_rounded,
              onChanged: (s) => setState(() => type = s),
            ),
            const Gap(),
            TextInput(specialty, 'Especialidade', hint: 'Ex.: motor, injeção, suspensão'),
            const Gap(),
            TextInput(contact, 'Pessoa de contato (opcional)', icon: Icons.person_rounded,
                capitalization: TextCapitalization.words),
            const Gap(),
            TextInput(address, 'Endereço', icon: Icons.place_rounded),
          ],
          const Gap(),
          TextInput(phone, 'Telefone', icon: Icons.call_rounded, keyboard: TextInputType.phone),
          const Gap(),
          TextInput(whatsapp, 'WhatsApp', icon: Icons.chat_rounded, keyboard: TextInputType.phone),
          const Gap(),
          TextInput(email, 'E-mail', icon: Icons.mail_rounded, keyboard: TextInputType.emailAddress),
          const Gap(),
          TextInput(document, isPro ? 'CPF' : 'CNPJ', keyboard: TextInputType.number),
          const Gap(),
          TextInput(notes, 'Observações', maxLines: 3),
        ],
      );
}

// ---------------------------------------------------------- Catálogo de serviços

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final list = [...store.services]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          return Scaffold(
            appBar: AppBar(title: const Text('Catálogo de serviços')),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ServiceForm())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Serviço'),
            ),
            body: list.isEmpty
                ? Center(
                    child: EmptyState(
                      icon: Icons.list_alt_rounded,
                      title: 'Catálogo vazio',
                      message:
                          'Cadastre serviços com intervalo e garantia padrão. Ao registrar uma manutenção, tudo é preenchido automaticamente.',
                      actionLabel: 'Adicionar serviços comuns',
                      onAction: () async {
                        for (final s in _defaults()) {
                          await store.saveService(s);
                        }
                      },
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final s = list[i];
                      return AppCard(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceForm(service: s))),
                        child: Row(children: [
                          const IconBadge(Icons.build_circle_rounded, tone: Tone.violet),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text(
                                [
                                  s.category,
                                  if (s.intervalKm != null) 'a cada ${km(s.intervalKm!)}',
                                  if (s.intervalMonths != null) 'ou ${s.intervalMonths} meses',
                                ].join(' · '),
                                style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                              ),
                            ]),
                          ),
                          if (s.referencePrice > 0) Text(money(s.referencePrice), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      );
                    },
                  ),
          );
        },
      );

  static List<ServiceItem> _defaults() => [
        ServiceItem(id: newId(), name: 'Troca de óleo e filtro', category: 'Motor', intervalKm: 10000, intervalMonths: 12, warrantyMonths: 3),
        ServiceItem(id: newId(), name: 'Filtro de ar', category: 'Motor', intervalKm: 15000, intervalMonths: 12),
        ServiceItem(id: newId(), name: 'Filtro de cabine', category: 'Ar-condicionado', intervalKm: 15000, intervalMonths: 12),
        ServiceItem(id: newId(), name: 'Pastilhas de freio', category: 'Freios', intervalKm: 30000, warrantyMonths: 3),
        ServiceItem(id: newId(), name: 'Alinhamento e balanceamento', category: 'Pneus', intervalKm: 10000, intervalMonths: 6),
        ServiceItem(id: newId(), name: 'Correia dentada', category: 'Motor', intervalKm: 60000, intervalMonths: 48, warrantyMonths: 6),
        ServiceItem(id: newId(), name: 'Fluido de freio', category: 'Freios', intervalMonths: 24),
        ServiceItem(id: newId(), name: 'Revisão geral', category: 'Outros', intervalKm: 10000, intervalMonths: 12, warrantyMonths: 3),
      ];
}

class ServiceForm extends StatefulWidget {
  final ServiceItem? service;
  const ServiceForm({super.key, this.service});
  @override
  State<ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<ServiceForm> {
  final key = GlobalKey<FormState>();
  late final s = widget.service;
  late String category = s?.category ?? 'Motor';
  late final name = TextEditingController(text: s?.name);
  late final intervalKm = TextEditingController(text: s?.intervalKm?.round().toString());
  late final intervalMonths = TextEditingController(text: s?.intervalMonths?.toString());
  late final warranty = TextEditingController(text: s?.warrantyMonths?.toString());
  late final price = TextEditingController(text: moneyText(s?.referencePrice));
  late final description = TextEditingController(text: s?.description);

  @override
  Widget build(BuildContext context) => FormPage(
        title: s == null ? 'Novo serviço' : 'Editar serviço',
        formKey: key,
        onDelete: s == null
            ? null
            : () async {
                if (await confirmDialog(context, title: 'Excluir do catálogo?', message: 'As manutenções já registradas não mudam.')) {
                  await store.deleteService(s!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
        onSave: () async {
          await store.saveService(ServiceItem(
            id: s?.id ?? newId(),
            name: name.text.trim(),
            category: category,
            intervalKm: parseNum(intervalKm.text),
            intervalMonths: int.tryParse(intervalMonths.text),
            warrantyMonths: int.tryParse(warranty.text),
            referencePrice: parseNum(price.text) ?? 0,
            description: description.text.trim(),
          ));
          if (context.mounted) Navigator.pop(context);
        },
        children: [
          TextInput(name, 'Nome do serviço', required: true, icon: Icons.build_rounded),
          const Gap(),
          OptionInput(
            label: 'Categoria',
            value: category,
            optionsKey: 'serviceCategory',
            defaults: const ['Motor', 'Freios', 'Suspensão', 'Pneus', 'Elétrica', 'Ar-condicionado', 'Transmissão', 'Carroceria', 'Outros'],
            icon: Icons.category_rounded,
            onChanged: (v) => setState(() => category = v),
          ),
          const FormSection('Intervalo recomendado',
              subtitle: 'Usado para prever a próxima troca. Consulte o manual do veículo.', icon: Icons.event_repeat_rounded),
          Row(children: [
            Expanded(child: TextInput(intervalKm, 'A cada', number: true, suffix: 'km')),
            const Gap(),
            Expanded(child: TextInput(intervalMonths, 'Ou a cada', number: true, suffix: 'meses')),
          ]),
          const Gap(),
          TextInput(warranty, 'Garantia padrão do serviço', number: true, suffix: 'meses', icon: Icons.verified_user_rounded),
          const Gap(),
          TextInput(price, 'Valor de referência', money: true),
          const Gap(),
          TextInput(description, 'Descrição', maxLines: 3),
        ],
      );
}
