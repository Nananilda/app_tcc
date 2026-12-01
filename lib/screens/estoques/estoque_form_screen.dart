import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/botoes.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/campo_selecao.dart';
import '../../widgets/campos.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/section_card.dart';
import '../../widgets/tela_padrao.dart';

/// Cadastro ([id] nulo) ou edição de estoque — equivale a estoques/formulario.php.
/// Na edição, a área "Desativar" encerra o uso preservando todo o histórico.
class EstoqueFormScreen extends StatefulWidget {
  const EstoqueFormScreen({super.key, this.id});

  final int? id;

  @override
  State<EstoqueFormScreen> createState() => _EstoqueFormScreenState();
}

class _EstoqueFormScreenState extends State<EstoqueFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _localizacao = TextEditingController();
  final _descricao = TextEditingController();
  bool _ativo = true;
  Estoque? _estoque;

  bool _carregando = true;
  bool _salvando = false;
  bool _confirmandoDesativacao = false;
  bool _desativando = false;
  ResultadoOperacao? _resultado;

  bool get _editando => widget.id != null;
  String get _padraoVoltar =>
      _editando ? '/estoques/${widget.id}' : '/estoques';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _nome.dispose();
    _localizacao.dispose();
    _descricao.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    if (_editando) {
      final r = await context.read<AppState>().buscarEstoque(widget.id!);
      if (!mounted) return;
      if (r.ok) {
        final e = r.dados!;
        _estoque = e;
        _nome.text = e.nome;
        _localizacao.text = e.localizacao;
        _descricao.text = e.descricao;
        _ativo = e.ativo;
      } else {
        _resultado = ResultadoOperacao(erros: [r.erro!]);
      }
    }
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    final r = await context.read<AppState>().salvarEstoque(
      id: widget.id,
      nome: _nome.text,
      descricao: _descricao.text,
      localizacao: _localizacao.text,
      ativo: _ativo,
    );
    if (!mounted) return;
    setState(() => _salvando = false);
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    voltar(context, padrao: _padraoVoltar, mensagem: r.mensagem);
  }

  Future<void> _desativar() async {
    setState(() => _desativando = true);
    final r = await context.read<AppState>().desativarEstoque(widget.id!);
    if (!mounted) return;
    setState(() {
      _desativando = false;
      _confirmandoDesativacao = false;
    });
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    voltar(context, padrao: _padraoVoltar, mensagem: r.mensagem);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final titulo = _editando ? 'Editar estoque' : 'Cadastrar estoque';

    return TelaPadrao(
      modulo: ModuloAkron.estoques,
      tituloPagina: titulo,
      children: [
        CabecalhoPagina(
          titulo: titulo,
          subtitulo:
              'Organize o local monitorado. Desativar preserva todo o histórico de sensores, leituras e alertas.',
          modulo: ModuloAkron.estoques,
        ),
        AreaFeedback(resultado: _resultado),
        if (_carregando)
          const LinearProgressIndicator(minHeight: 2)
        else
          SectionCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinhaResponsiva(
                    larguraMinima: 200,
                    filhos: [
                      TextFormField(
                        controller: _nome,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nome *',
                          counterText: '',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                        validator: (v) => (v ?? '').trim().length < 3
                            ? 'Informe um nome com pelo menos 3 caracteres.'
                            : null,
                      ),
                      TextFormField(
                        controller: _localizacao,
                        maxLength: 150,
                        decoration: const InputDecoration(
                          labelText: 'Localização',
                          counterText: '',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                      ),
                      TextFormField(
                        controller: _descricao,
                        maxLength: 2000,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Descrição',
                          counterText: '',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CampoSelecao<bool>(
                            rotulo: 'Status *',
                            valor: _ativo,
                            itens: const [
                              DropdownMenuItem(
                                value: true,
                                child: Text('Ativo'),
                              ),
                              DropdownMenuItem(
                                value: false,
                                child: Text('Inativo'),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _ativo = v ?? true),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Estoques inativos não recebem novas leituras.',
                            style: TextStyle(fontSize: 12, color: c.textoSuave),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      BotaoPrincipal(
                        texto: 'Salvar estoque',
                        ocupado: _salvando,
                        aoPressionar: _salvar,
                      ),
                      BotaoCancelar(padrao: _padraoVoltar),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_editando && _estoque != null && _estoque!.ativo)
          SectionCard(
            corBorda: c.erroBorda,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Desativar',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: c.erro,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Desativar encerra o uso do estoque sem perder o histórico. A exclusão '
                  'definitiva (só para estoques sem sensores, leituras ou alertas) é feita '
                  'pelo sistema web.',
                  style: TextStyle(
                    color: c.textoSuave,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                if (_confirmandoDesativacao) ...[
                  const SizedBox(height: 12),
                  FeedbackBox.aviso(
                    'Desativar este estoque? Ele deixa de receber leituras; sensores, '
                    'leituras e alertas são preservados.',
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (!_confirmandoDesativacao)
                      OutlinedButton(
                        onPressed: () =>
                            setState(() => _confirmandoDesativacao = true),
                        child: const Text('Desativar estoque'),
                      )
                    else ...[
                      BotaoPerigo(
                        texto: 'Confirmar desativação',
                        ocupado: _desativando,
                        aoPressionar: _desativar,
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            setState(() => _confirmandoDesativacao = false),
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
