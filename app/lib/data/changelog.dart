/// Histórico de novidades exibido em "Mais → Novidades da versão".
/// A entrada mais recente fica no topo.
class ChangelogEntry {
  final String title;
  final String date;
  final List<String> items;
  const ChangelogEntry(this.title, this.date, this.items);
}

/// Versão do app, informada na compilação (--dart-define=APP_VERSION=...).
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');

const changelog = <ChangelogEntry>[
  ChangelogEntry('Validações e backup conferido', '22/12/2026', [
    'Ao restaurar, o app confere o arquivo e mostra quantos registros ele tem antes de substituir.',
    'Manutenção com data futura ou odômetro menor que o atual pede confirmação, para evitar lançamento errado.',
  ]),
  ChangelogEntry('Editar peças sem excluir', '22/12/2026', [
    'Na manutenção, toque numa peça ou serviço adicionado (ou no lápis ao lado) para corrigir o texto sem excluir e lançar de novo.',
  ]),
  ChangelogEntry('Consumo real e backup mais seguro', '22/12/2026', [
    'Consumo médio agora mede de tanque completo a tanque completo, somando os abastecimentos parciais do caminho.',
    'Antes de restaurar um backup, o app guarda uma cópia de segurança dos dados atuais.',
    'A tela Mais mostra a data do último backup exportado.',
  ]),
  ChangelogEntry('Próximos avisos organizados por serviço', '14/11/2026', [
    'Próximos avisos agora mostram um cartão por serviço, garantia ou documento, com as datas dos lembretes dentro.',
    'O contador da aba mostra quantos serviços têm avisos, e não a quantidade de lembretes.',
  ]),
  ChangelogEntry('Relatórios, sininho e repetir serviço', '14/11/2026', [
    'Relatórios: filtre gastos e serviços por hoje, este mês, mês passado, 30 dias, ano ou datas à sua escolha, e exporte para planilha.',
    'Sininho no topo com o histórico de notificações e a lista de próximos avisos agendados.',
    'Gastos por mês: escolha entre 6 meses ou 1 ano, com total e média do período.',
    'Repetir serviço: abra uma manutenção e crie a próxima troca já preenchida.',
    'Correção de textos que estouravam a tela em celulares pequenos.',
  ]),
  ChangelogEntry('Anexos, moeda e peças em lista', '14/11/2026', [
    'Manutenção: anexe fotos (câmera ou galeria) e PDF da nota fiscal ou do orçamento.',
    'Peças utilizadas em forma de lista: adicione e remova quantas quiser.',
    'Todos os valores em moeda (R\$ 1.234,56), formatados enquanto você digita.',
    'Avisos de garantia 30 e 5 dias antes e no dia do vencimento.',
    'Avisos de manutenção no prazo escolhido, 5 dias antes e no dia.',
    'Avisos de documentos 5 dias antes, na véspera e no dia.',
    'Se o horário do aviso do dia já passou, ele chega assim que o app é aberto.',
    'Campo de data não quebra mais em duas linhas.',
    'Tela "Novidades da versão" em Mais.',
  ]),
  ChangelogEntry('Parceiros separados e atualizações sem desinstalar', '14/11/2026', [
    'Parceiros em duas abas: Estabelecimentos e Profissionais, com cadastros independentes.',
    'Na manutenção, escolha o estabelecimento e o profissional já cadastrados ou cadastre na hora.',
    'Média mensal de gastos considera só os meses com gasto.',
    'Novas versões instalam por cima da anterior, sem perder dados.',
  ]),
  ChangelogEntry('Painel completo e notificações', '14/11/2026', [
    'Início com gasto do mês, do ano, total e custo por km.',
    'Garantias a vencer com contagem regressiva, próximos vencimentos e gastos por categoria.',
    'Telas atualizam na hora após salvar.',
    'Correção das notificações e pedido de permissão ao abrir o app.',
  ]),
  ChangelogEntry('Primeira versão nativa', '14/11/2026', [
    'App Android nativo: manutenções, garantias, abastecimentos, despesas e documentos.',
    'Importação do backup do app antigo.',
  ]),
];
