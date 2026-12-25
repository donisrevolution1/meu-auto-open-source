import 'package:flutter/material.dart';

import '../data/store.dart';
import 'screens/dashboard_screen.dart';
import 'screens/finance_screen.dart';
import 'screens/maintenance_screen.dart';
import 'screens/more_screen.dart';
import 'screens/quick_add.dart';
import 'screens/warranty_screen.dart';
import 'theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  static void goTo(BuildContext context, int tab) =>
      context.findAncestorStateOfType<_HomeShellState>()?.select(tab);

  static const tabDashboard = 0, tabMaintenance = 1, tabWarranty = 2, tabFinance = 3, tabMore = 4;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  void select(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final soon = AppStore.instance.warranties().where((w) => w.soon).length;
          return PopScope(
            canPop: index == 0,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) select(0);
            },
            child: Scaffold(
              // Instâncias novas (sem const) a cada mudança nos dados, para que
              // todas as abas sejam redesenhadas com as informações atuais.
              body: IndexedStack(index: index, children: [
                DashboardScreen(key: const ValueKey('dash')),
                MaintenanceScreen(key: const ValueKey('maint')),
                WarrantyScreen(key: const ValueKey('warr')),
                FinanceScreen(key: const ValueKey('fin')),
                MoreScreen(key: const ValueKey('more')),
              ]),
              floatingActionButton: index == 4
                  ? null
                  : FloatingActionButton(
                      tooltip: 'Novo registro',
                      onPressed: () => showQuickAdd(context),
                      child: const Icon(Icons.add_rounded, size: 28),
                    ),
              bottomNavigationBar: DecoratedBox(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                child: NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: select,
                  destinations: [
                    const NavigationDestination(
                        icon: Icon(Icons.space_dashboard_outlined),
                        selectedIcon: Icon(Icons.space_dashboard_rounded),
                        label: 'Início'),
                    const NavigationDestination(
                        icon: Icon(Icons.build_outlined), selectedIcon: Icon(Icons.build_rounded), label: 'Serviços'),
                    NavigationDestination(
                        icon: Badge(isLabelVisible: soon > 0, label: Text('$soon'), child: const Icon(Icons.verified_user_outlined)),
                        selectedIcon:
                            Badge(isLabelVisible: soon > 0, label: Text('$soon'), child: const Icon(Icons.verified_user_rounded)),
                        label: 'Garantias'),
                    const NavigationDestination(
                        icon: Icon(Icons.account_balance_wallet_outlined),
                        selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                        label: 'Gastos'),
                    const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Mais'),
                  ],
                ),
              ),
            ),
          );
        },
      );
}
