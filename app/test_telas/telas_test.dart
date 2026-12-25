// Validação visual: abre cada tela, formulário e menu do app com dados de
// exemplo, em dois tamanhos de celular, e salva uma foto (PNG) de cada uma.
// Qualquer texto/elemento que estoure o espaço (overflow) faz o teste falhar.
//
// Rodar: flutter test test_telas --update-goldens

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:meu_auto/data/logic.dart';
import 'package:meu_auto/data/models.dart';
import 'package:meu_auto/data/store.dart';
import 'package:meu_auto/services/notifications.dart';
import 'package:meu_auto/ui/home_shell.dart';
import 'package:meu_auto/ui/screens/documents_screen.dart';
import 'package:meu_auto/ui/screens/finance_screen.dart';
import 'package:meu_auto/ui/screens/maintenance_screen.dart';
import 'package:meu_auto/ui/screens/more_screen.dart';
import 'package:meu_auto/ui/screens/notifications_screen.dart';
import 'package:meu_auto/ui/screens/partners_screen.dart';
import 'package:meu_auto/ui/screens/reports_screen.dart';
import 'package:meu_auto/ui/screens/vehicles_screen.dart';
import 'package:meu_auto/ui/theme.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
      any = true;
    }
  }
  if (any) await loader.load();
}

void _seed() {
  final s = AppStore.instance;
  final now = DateTime.now();
  DateTime d(int days) => DateTime(now.year, now.month, now.day).add(Duration(days: days));
  s.vehicles = [
    Vehicle(id: 'v1', brand: 'Toyota', model: 'Corolla', year: 2021, plate: 'ABC1D23', odometer: 58200, version: 'XEi 2.0'),
    Vehicle(id: 'v2', brand: 'Honda', model: 'CG 160 Titan', year: 2019, plate: 'QWE4R56', odometer: 31500, fuelType: 'Gasolina'),
  ];
  s.partners = [
    Partner(id: 'e1', name: 'Oficina Central do Bairro', type: 'Oficina', specialty: 'motor e injeção', phone: '(11) 3333-4444', whatsapp: '(11) 99999-8888'),
    Partner(id: 'e2', name: 'Auto Peças Brasil', type: 'Loja de peças', phone: '(11) 2222-1111'),
    Partner(id: 'p1', name: 'João da Silva', kind: Partner.professionalKind, specialty: 'mecânico', establishmentId: 'e1', whatsapp: '(11) 98888-7777'),
    Partner(id: 'p2', name: 'Carlos Eletricista', kind: Partner.professionalKind, specialty: 'auto elétrica'),
  ];
  s.services = [
    ServiceItem(id: 's1', name: 'Troca de óleo e filtro', category: 'Motor', intervalKm: 10000, intervalMonths: 12, warrantyMonths: 3, referencePrice: 320),
    ServiceItem(id: 's2', name: 'Pastilhas de freio', category: 'Freios', intervalKm: 30000, warrantyMonths: 3),
  ];
  s.maintenances = [
    Maintenance(id: 'm1', vehicleId: 'v1', name: 'Troca de pastilhas de freio dianteiras', date: d(-170), odometer: 52000, amount: 480,
        parts: 'Pastilhas Bosch cerâmicas', partnerId: 'e1', professionalId: 'p1', warrantyServiceMonths: 3, warrantyPartsMonths: 6, warrantyNotes: 'NF 4521 · apresentar a nota'),
    Maintenance(id: 'm2', vehicleId: 'v1', name: 'Troca de óleo e filtro', date: d(-40), odometer: 57000, amount: 320,
        nextOdo: 67000, nextDate: d(1095), partnerId: 'e1', warrantyServiceMonths: 3, warrantyPartsKm: 10000,
        parts: 'Óleo 5W30 sintético\nFiltro de óleo Tecfil\nArruela do cárter'),
    Maintenance(id: 'm3', vehicleId: 'v1', name: 'Alinhamento e balanceamento', date: d(-200), odometer: 50000, amount: 150,
        nextDate: d(10), professionalId: 'p2', warrantyServiceMonths: 3),
    Maintenance(id: 'm4', vehicleId: 'v2', name: 'Revisão geral', date: d(-400), odometer: 25000, amount: 890,
        nextDate: d(-5), nextOdo: 30000),
  ];
  s.fuels = [
    Fuel(id: 'f1', vehicleId: 'v1', date: d(-30), odometer: 56500, liters: 42.5, pricePerLiter: 6.09, total: 258.83),
    Fuel(id: 'f2', vehicleId: 'v1', date: d(-5), odometer: 58100, fuelType: 'Etanol', liters: 40, pricePerLiter: 4.19, total: 167.6),
  ];
  s.expenses = [
    Expense(id: 'x1', vehicleId: 'v1', description: 'Lavagem completa com cera', category: 'Lavagem', date: d(-12), amount: 80),
    Expense(id: 'x2', vehicleId: 'v1', description: 'Estacionamento shopping', category: 'Estacionamento e pedágio', date: d(-60), amount: 1500),
  ];
  s.documents = [
    VehicleDocument(id: 'd1', vehicleId: 'v1', name: 'Licenciamento 2026', type: 'Licenciamento', dueDate: d(20), amount: 160.5),
    VehicleDocument(id: 'd2', vehicleId: 'v1', name: 'IPVA 2026', type: 'IPVA', dueDate: d(-3), amount: 2850),
    VehicleDocument(id: 'd3', vehicleId: 'v2', name: 'Seguro anual', type: 'Seguro', dueDate: d(-30), amount: 1200, paidDate: d(-35)),
  ];
  s.activeVehicleId = null;
  s.loaded = true;
}

Widget _app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

/// Larguras de celular testadas: pequena (360) e comum (412).
const _widths = [360.0, 412.0];

Future<void> _shot(WidgetTester tester, String name, Widget home,
    {double height = 860, Future<void> Function(WidgetTester)? before}) async {
  for (final w in _widths) {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(w * 2, height * 2);
    _seed();
    await tester.pumpWidget(const SizedBox()); // começa do zero a cada tamanho
    await tester.pumpWidget(_app(home));
    await tester.pumpAndSettle();
    if (before != null) await before(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${w.toInt()}/$name.png'));
  }
  tester.view.reset();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
    await _loadFont('Roboto', [
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
    ]);
    await _loadFont('MaterialIcons', ['$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  // ------------------------------------------------------------ abas principais
  for (final (i, name) in [(0, '01_inicio'), (1, '02_manutencoes'), (2, '03_garantias'), (3, '04_gastos'), (4, '05_mais')]) {
    testWidgets('aba $name', (t) async {
      await _shot(t, name, const HomeShell(), height: i == 0 ? 2600 : 1400, before: (t) async {
        if (i > 0) {
          await t.tap(find.byType(NavigationDestination).at(i));
          await t.pumpAndSettle();
        }
      });
    });
  }

  testWidgets('início com gráfico de 1 ano', (t) async {
    await _shot(t, '06b_inicio_grafico_1_ano', const HomeShell(), height: 2600, before: (t) async {
      await t.tap(find.text('1 ano'));
      await t.pumpAndSettle();
    });
  });

  testWidgets('início com um veículo selecionado', (t) async {
    await _shot(t, '06_inicio_um_veiculo', const HomeShell(), height: 2600, before: (t) async {
      AppStore.instance.activeVehicleId = 'v1';
      await t.pumpAndSettle();
    });
  });

  testWidgets('início vazio (primeiro uso)', (t) async {
    await _shot(t, '07_inicio_vazio', const HomeShell(), height: 1600, before: (t) async {
      final s = AppStore.instance;
      s.vehicles = [];
      s.maintenances = [];
      s.fuels = [];
      s.expenses = [];
      s.documents = [];
      s.partners = [];
      s.activeVehicleId = null;
      s.notifyListeners();
      await t.pumpAndSettle();
    });
  });

  testWidgets('menu novo registro', (t) async {
    await _shot(t, '08_novo_registro', const HomeShell(), before: (t) async {
      await t.tap(find.byType(FloatingActionButton));
      await t.pumpAndSettle();
    });
  });

  testWidgets('abas de gastos', (t) async {
    await _shot(t, '09_gastos_abastecimentos', const FinanceScreen(), height: 1200, before: (t) async {
      await t.tap(find.widgetWithText(Tab, 'Abastecimentos'));
      await t.pumpAndSettle();
    });
    await _shot(t, '10_gastos_despesas', const FinanceScreen(), height: 1200, before: (t) async {
      await t.tap(find.widgetWithText(Tab, 'Despesas'));
      await t.pumpAndSettle();
    });
  });

  // ------------------------------------------------------------ listas
  testWidgets('veículos', (t) => _shot(t, '11_veiculos', const VehiclesScreen(), height: 1000));
  testWidgets('documentos', (t) => _shot(t, '12_documentos', const DocumentsScreen(), height: 1000));
  testWidgets('parceiros', (t) async {
    await _shot(t, '13_parceiros_estabelecimentos', const PartnersScreen(), height: 1000);
    await _shot(t, '14_parceiros_profissionais', const PartnersScreen(initialTab: 1), height: 1000);
  });
  testWidgets('novidades', (t) => _shot(t, '16_novidades', const ChangelogScreen(), height: 1600));
  testWidgets('relatórios', (t) async {
    await _shot(t, '17_relatorios_mes', const ReportsScreen(), height: 1800);
    await _shot(t, '18_relatorios_ano', const ReportsScreen(), height: 1800, before: (t) async {
      await t.tap(find.text('Este ano'));
      await t.pumpAndSettle();
    });
  });
  testWidgets('notificações', (t) => _shot(t, '19_notificacoes', const NotificationsScreen(), height: 900));
  testWidgets('próximos avisos agrupados', (t) async {
    await _shot(t, '19b_proximos_avisos', const NotificationsScreen(), height: 1200, before: (t) async {
      await Notifications.instance.debugSetAgenda(AppStore.instance);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(Tab, 'Próximos (2)'));
      await t.pumpAndSettle();
    });
  });
  testWidgets('repetir serviço', (t) async {
    _seed();
    final src = AppStore.instance.maintenances.firstWhere((e) => e.id == 'm2');
    await _shot(t, '21b_form_repetir_servico', MaintenanceForm(copyFrom: src), height: 2800);
  });
  testWidgets('catálogo', (t) => _shot(t, '15_catalogo', const ServicesScreen(), height: 1000));

  // ------------------------------------------------------------ formulários
  Maintenance m(String id) => AppStore.instance.maintenances.firstWhere((e) => e.id == id);
  testWidgets('form manutenção nova', (t) => _shot(t, '20_form_manutencao_nova', const MaintenanceForm(), height: 2600));
  testWidgets('form manutenção com garantia', (t) async {
    _seed();
    await _shot(t, '21_form_manutencao_editar', MaintenanceForm(maintenance: m('m2')), height: 2600);
  });
  testWidgets('form abastecimento', (t) => _shot(t, '22_form_abastecimento', const FuelForm(), height: 1300));
  testWidgets('form despesa', (t) => _shot(t, '23_form_despesa', const ExpenseForm(), height: 1300));
  testWidgets('form documento', (t) => _shot(t, '24_form_documento', const DocumentForm(), height: 1400));
  testWidgets('form documento pago', (t) async {
    _seed();
    final doc = AppStore.instance.documents.firstWhere((e) => e.id == 'd3');
    await _shot(t, '25_form_documento_pago', DocumentForm(document: doc), height: 1500);
  });
  testWidgets('form veículo', (t) => _shot(t, '26_form_veiculo', const VehicleForm(), height: 1300));
  testWidgets('form estabelecimento', (t) => _shot(t, '27_form_estabelecimento', const PartnerForm(), height: 1700));
  testWidgets('form profissional', (t) =>
      _shot(t, '28_form_profissional', const PartnerForm(kind: Partner.professionalKind), height: 1500));
  testWidgets('form serviço do catálogo', (t) => _shot(t, '29_form_servico', const ServiceForm(), height: 1400));

  // ------------------------------------------------------------ regras de negócio
  test('média mensal considera só meses com gasto', () {
    _seed();
    final s = AppStore.instance;
    s.maintenances = [];
    s.fuels = [];
    s.documents = [];
    final now = DateTime.now();
    s.expenses = [Expense(id: 'a', vehicleId: 'v1', description: 'x', date: DateTime(now.year, now.month, 1), amount: 1500)];
    final months = List.generate(6, (i) => DateTime(now.year, now.month - 5 + i));
    final withSpend = months.map(s.spentInMonth).where((t) => t > 0).toList();
    expect(withSpend.reduce((a, b) => a + b) / withSpend.length, 1500);
  });

  test('garantia: vence no que acontecer primeiro e soma meses corretamente', () {
    final base = Maintenance(id: 'z', vehicleId: 'v', name: 'x', date: DateTime(2026, 1, 31), odometer: 1000,
        warrantyServiceMonths: 1, warrantyPartsKm: 500);
    final ws = warrantiesOf(base, 1600);
    expect(ws.first.endDate, DateTime(2026, 2, 28)); // 31/jan + 1 mês = 28/fev
    expect(ws.last.expired, isTrue); // rodou 600 km com limite de 500
  });

  test('data formatada sempre completa', () {
    expect(fmtDate(DateTime(2027, 11, 14)), '14/11/2027');
  });
}
