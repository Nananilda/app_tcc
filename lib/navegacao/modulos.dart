import 'package:flutter/material.dart';

/// Grupos de navegação do painel, na ordem de exibição (iguais a
/// `gruposModulos()` em app/views/partials/modulos.php do sistema web).
enum GrupoModulo {
  monitoramento(
    'Monitoramento',
    'Acompanhe o que está acontecendo agora e no histórico.',
  ),
  gestao('Gestão', 'Organize estoques, sensores e acessos.'),
  pessoal('Pessoal', 'Sua conta e preferências.');

  final String titulo;
  final String descricao;

  const GrupoModulo(this.titulo, this.descricao);
}

/// Um módulo do ÁKRON: cartão no painel e identidade (nome, ícone, grupo e cor
/// de destaque) no cabeçalho de cada tela. Registro ÚNICO, como
/// `modulosAkron()` no web, para que painel e cabeçalho nunca divirjam.
///
/// [admin] apenas oculta o atalho; o acesso real continua sendo conferido nas
/// rotas (router.dart) e no servidor.
enum ModuloAkron {
  graficos(
    grupo: GrupoModulo.monitoramento,
    titulo: 'Gráficos de sensores',
    icone: Icons.show_chart_rounded,
    rota: '/graficos',
    descricao: 'Valores atuais e histórico de cada variável ambiental.',
    acentoClaro: Color(0xFF3B82A6),
    acentoEscuro: Color(0xFF6BB3D6),
  ),
  alertas(
    grupo: GrupoModulo.monitoramento,
    titulo: 'Alertas',
    icone: Icons.warning_amber_rounded,
    rota: '/alertas',
    descricao: 'Irregularidades detectadas, com reconhecimento e resolução.',
    acentoClaro: Color(0xFFB7791F),
    acentoEscuro: Color(0xFFE0A83F),
  ),
  relatorios(
    grupo: GrupoModulo.monitoramento,
    titulo: 'Relatórios',
    icone: Icons.description_outlined,
    rota: '/relatorios',
    descricao: 'Estatísticas por período e exportação em CSV ou PDF.',
    acentoClaro: Color(0xFF5B6DB3),
    acentoEscuro: Color(0xFF8E9EE0),
  ),
  consulta(
    grupo: GrupoModulo.monitoramento,
    titulo: 'Consulta de sensores',
    icone: Icons.manage_search_rounded,
    rota: '/sensores',
    descricao: 'Última leitura e situação de comunicação de cada sensor.',
    acentoClaro: Color(0xFF2F8A88),
    acentoEscuro: Color(0xFF5CC2BD),
  ),
  estoques(
    grupo: GrupoModulo.gestao,
    titulo: 'Gestão de estoques',
    icone: Icons.warehouse_outlined,
    rota: '/estoques',
    descricao: 'Condições ambientais, sensores e alertas de cada estoque.',
    descricaoAdmin:
        'Cadastre estoques e acompanhe condições, sensores e alertas.',
    acentoClaro: Color(0xFF4F6B85),
    acentoEscuro: Color(0xFF8CA6BE),
  ),
  sensores(
    grupo: GrupoModulo.gestao,
    titulo: 'Gestão de sensores',
    icone: Icons.sensors_rounded,
    rota: '/sensores/gestao',
    admin: true,
    descricao: 'Cadastro, limites ambientais e situação dos sensores.',
    acentoClaro: Color(0xFF7062A8),
    acentoEscuro: Color(0xFFA595DC),
  ),
  usuarios(
    grupo: GrupoModulo.gestao,
    titulo: 'Gestão de usuários',
    icone: Icons.groups_2_outlined,
    rota: '/usuarios',
    admin: true,
    descricao: 'Perfis, situação das contas e estoques autorizados.',
    acentoClaro: Color(0xFF4D8A72),
    acentoEscuro: Color(0xFF7CC7A4),
  ),
  pessoal(
    grupo: GrupoModulo.pessoal,
    titulo: 'Configurações pessoais',
    icone: Icons.settings_outlined,
    rota: '/perfil',
    descricao: 'Foto, nome, aparência, senha e estoques autorizados.',
    acentoClaro: Color(0xFFA0678A),
    acentoEscuro: Color(0xFFCF9BBD),
  );

  const ModuloAkron({
    required this.grupo,
    required this.titulo,
    required this.icone,
    required this.rota,
    required this.descricao,
    required this.acentoClaro,
    required this.acentoEscuro,
    this.descricaoAdmin,
    this.admin = false,
  });

  final GrupoModulo grupo;
  final String titulo;
  final IconData icone;
  final String rota;
  final String descricao;
  final String? descricaoAdmin;
  final bool admin;
  final Color acentoClaro;
  final Color acentoEscuro;

  /// Cor de destaque do módulo no tema atual.
  Color acento(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? acentoEscuro
      : acentoClaro;

  /// Descrição exibida no painel (administradores veem a versão de gestão).
  String descricaoPara({required bool ehAdmin}) =>
      ehAdmin ? (descricaoAdmin ?? descricao) : descricao;

  /// Módulos visíveis para o perfil (usuário comum não vê os de administração).
  static List<ModuloAkron> visiveis({required bool ehAdmin}) => [
    for (final m in values)
      if (!m.admin || ehAdmin) m,
  ];
}
