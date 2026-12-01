import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/campos.dart';
import '../../widgets/grade.dart';

/// "Estoques autorizados" no cadastro e na edição de usuário (como no web):
/// cartões selecionáveis com nome, localização, descrição e situação.
/// Administrador enxerga todos os estoques, independentemente da seleção.
class SelecaoEstoquesUsuario extends StatefulWidget {
  const SelecaoEstoquesUsuario({
    super.key,
    required this.tipo,
    required this.selecionados,
    required this.aoMudar,
  });

  final TipoUsuario tipo;
  final Set<int> selecionados;
  final ValueChanged<Set<int>> aoMudar;

  @override
  State<SelecaoEstoquesUsuario> createState() => _SelecaoEstoquesUsuarioState();
}

class _SelecaoEstoquesUsuarioState extends State<SelecaoEstoquesUsuario> {
  @override
  void initState() {
    super.initState();
    // O administrador logado vê todos os estoques; a lista é carregada uma vez.
    final app = context.read<AppState>();
    if (app.estoques.isEmpty) app.carregarEstoques();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final estoques = context.watch<AppState>().estoques;
    final admin = widget.tipo == TipoUsuario.admin;

    return GrupoCampos(
      titulo: 'Estoques autorizados',
      children: [
        Text(
          'Administradores acessam todos os estoques. Usuários comuns acessam apenas os '
          'selecionados. Nenhuma seleção significa nenhum acesso.',
          style: TextStyle(color: c.textoSuave, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 14),
        if (estoques.isEmpty)
          Text(
            'Nenhum estoque cadastrado. Cadastre um estoque para liberar o acesso.',
            style: TextStyle(color: c.textoSuave, fontSize: 13),
          )
        else
          GradeResponsiva(
            larguraMinima: 200,
            maximoColunas: 4,
            espaco: 12,
            filhos: [
              for (final e in estoques)
                _CartaoEstoqueSelecionavel(
                  nome: e.nome,
                  localizacao: e.localizacao,
                  descricao: e.descricao,
                  ativo: e.ativo,
                  marcado: admin || widget.selecionados.contains(e.id),
                  habilitado: !admin,
                  aoMudar: (marcado) {
                    final novo = {...widget.selecionados};
                    marcado ? novo.add(e.id) : novo.remove(e.id);
                    widget.aoMudar(novo);
                  },
                ),
            ],
          ),
      ],
    );
  }
}

class _CartaoEstoqueSelecionavel extends StatelessWidget {
  const _CartaoEstoqueSelecionavel({
    required this.nome,
    required this.localizacao,
    required this.descricao,
    required this.ativo,
    required this.marcado,
    required this.habilitado,
    required this.aoMudar,
  });

  final String nome;
  final String localizacao;
  final String descricao;
  final bool ativo;
  final bool marcado;
  final bool habilitado;
  final ValueChanged<bool> aoMudar;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final pequeno = TextStyle(color: c.textoSuave, fontSize: 12, height: 1.4);
    return Semantics(
      container: true,
      checked: marcado,
      enabled: habilitado,
      label: [
        nome,
        if (localizacao.isNotEmpty) localizacao,
        ativo ? 'Ativo' : 'Inativo',
      ].join('. '),
      onTap: habilitado ? () => aoMudar(!marcado) : null,
      excludeSemantics: true,
      child: Material(
        color: marcado ? c.fundoCardAlt : c.fundoCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: marcado ? c.primaria : c.borda,
            width: marcado ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: habilitado ? () => aoMudar(!marcado) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: marcado,
                  onChanged: habilitado ? (v) => aoMudar(v ?? false) : null,
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nome,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.texto,
                            fontSize: 14,
                          ),
                        ),
                        if (localizacao.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(localizacao, style: pequeno),
                        ],
                        if (descricao.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(descricao, style: pequeno),
                        ],
                        const SizedBox(height: 6),
                        Text(ativo ? 'Ativo' : 'Inativo', style: pequeno),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
