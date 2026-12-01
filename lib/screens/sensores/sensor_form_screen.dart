import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/estoque.dart';
import '../../models/sensor.dart';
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

/// Cadastro ([id] nulo) ou edição de sensor — equivale a editar_sensores.php.
class SensorFormScreen extends StatefulWidget {
  const SensorFormScreen({super.key, this.id, this.estoqueId});

  final int? id;

  /// Estoque pré-selecionado no cadastro (vindo da listagem filtrada ou do estoque).
  final int? estoqueId;

  @override
  State<SensorFormScreen> createState() => _SensorFormScreenState();
}

class _SensorFormScreenState extends State<SensorFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _localizacao = TextEditingController();
  final _intervalo = TextEditingController(text: '300');
  final _criticoMin = TextEditingController();
  final _atencaoMin = TextEditingController();
  final _atencaoMax = TextEditingController();
  final _criticoMax = TextEditingController();
  TipoSensor? _tipo;
  int? _estoqueId;
  StatusSensor _status = StatusSensor.ativo;
  Sensor? _sensor;

  bool _carregando = true;
  bool _salvando = false;
  ResultadoOperacao? _resultado;

  bool get _editando => widget.id != null;

  @override
  void initState() {
    super.initState();
    _estoqueId = widget.estoqueId;
    _carregar();
  }

  @override
  void dispose() {
    for (final c in [
      _nome,
      _localizacao,
      _intervalo,
      _criticoMin,
      _atencaoMin,
      _atencaoMax,
      _criticoMax,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    final app = context.read<AppState>();
    await app.carregarEstoques();
    if (_editando) {
      final r = await app.buscarSensor(widget.id!);
      if (!mounted) return;
      if (r.ok) {
        final s = r.dados!;
        String texto(double? v) => v == null ? '' : formatarNumero(v);
        _sensor = s;
        _nome.text = s.nome;
        _localizacao.text = s.localizacao ?? '';
        _intervalo.text = '${s.intervaloComunicacao}';
        _criticoMin.text = texto(s.limites.criticoMin);
        _atencaoMin.text = texto(s.limites.atencaoMin);
        _atencaoMax.text = texto(s.limites.atencaoMax);
        _criticoMax.text = texto(s.limites.criticoMax);
        _tipo = s.tipo;
        _estoqueId = s.estoqueId;
        _status = s.status;
      } else {
        _resultado = ResultadoOperacao(erros: [r.erro!]);
      }
    }
    if (mounted) setState(() => _carregando = false);
  }

  /// "36,5" ou "36.5" → 36.5; vazio → nulo.
  double? _numero(TextEditingController c) {
    final texto = c.text.trim().replaceAll('.', '').replaceAll(',', '.');
    final direto = double.tryParse(c.text.trim());
    return c.text.trim().isEmpty ? null : (direto ?? double.tryParse(texto));
  }

  String? _validarLimite(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final t = v.trim();
    return (double.tryParse(t) ?? double.tryParse(t.replaceAll(',', '.'))) ==
            null
        ? 'Número inválido.'
        : null;
  }

  Future<void> _salvar(List<Estoque> estoques) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    final estoque = estoques.where((e) => e.id == _estoqueId).firstOrNull;
    final r = await context.read<AppState>().salvarSensor(
      sensorId: widget.id,
      nome: _nome.text,
      tipo: _tipo,
      estoque: estoque,
      localizacao: _localizacao.text,
      status: _status,
      intervaloComunicacao: int.tryParse(_intervalo.text.trim()) ?? 0,
      limites: LimitesDoSensor(
        criticoMin: _numero(_criticoMin),
        atencaoMin: _numero(_atencaoMin),
        atencaoMax: _numero(_atencaoMax),
        criticoMax: _numero(_criticoMax),
      ),
    );
    if (!mounted) return;
    setState(() => _salvando = false);
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    // Sucesso: volta à página de origem (detalhes ou listagem), com a mensagem.
    voltar(
      context,
      padrao: _editando ? '/sensores/${widget.id}' : '/sensores/gestao',
      mensagem: r.mensagem,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    // Inativos só aparecem se já forem o estoque do sensor (transferência exige estoque ativo).
    final estoques = app.estoques
        .where((e) => e.ativo || e.id == _estoqueId)
        .toList();
    final unidade = _tipo?.unidade ?? '';
    final padraoVoltar = _editando
        ? '/sensores/${widget.id}'
        : '/sensores/gestao';

    Widget campoLimite(String rotulo, TextEditingController ctrl) =>
        TextFormField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          validator: _validarLimite,
          decoration: InputDecoration(
            labelText: rotulo,
            suffixText: unidade.isEmpty ? null : unidade,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        );

    return TelaPadrao(
      modulo: ModuloAkron.sensores,
      tituloPagina: _editando ? 'Editar sensor' : 'Cadastrar sensor',
      larguraMaxima: 1120,
      children: [
        CabecalhoPagina(
          titulo: _editando ? 'Editar sensor' : 'Cadastrar sensor',
          subtitulo:
              'Configure o sensor e os limites adequados aos materiais armazenados. Campos com * são obrigatórios.',
          modulo: ModuloAkron.sensores,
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
                  GrupoCampos(
                    titulo: 'Identificação',
                    children: [
                      LinhaResponsiva(
                        filhos: [
                          TextFormField(
                            controller: _nome,
                            maxLength: 100,
                            decoration: const InputDecoration(
                              labelText: 'Nome *',
                              counterText: '',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                            validator: (v) => (v ?? '').trim().length < 3
                                ? 'Nome do sensor deve ter ao menos 3 caracteres.'
                                : null,
                          ),
                          FormField<TipoSensor>(
                            initialValue: _tipo,
                            validator: (_) => _tipo == null
                                ? 'Selecione o tipo do sensor.'
                                : null,
                            builder: (campo) => CampoSelecao<TipoSensor>(
                              rotulo: 'Tipo *',
                              valor: _tipo,
                              dica: 'Selecione o tipo',
                              erro: campo.errorText,
                              itens: [
                                for (final t in TipoSensor.values)
                                  DropdownMenuItem(
                                    value: t,
                                    child: Text(t.rotuloComUnidade),
                                  ),
                              ],
                              onChanged: (v) {
                                setState(() => _tipo = v);
                                campo.didChange(v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GrupoCampos(
                    titulo: 'Localização e estoque',
                    children: [
                      LinhaResponsiva(
                        filhos: [
                          FormField<int>(
                            initialValue: _estoqueId,
                            validator: (_) => _estoqueId == null
                                ? 'Selecione o estoque do sensor.'
                                : null,
                            builder: (campo) => CampoSelecao<int>(
                              rotulo: 'Estoque *',
                              valor: estoques.any((e) => e.id == _estoqueId)
                                  ? _estoqueId
                                  : null,
                              dica: 'Selecione o estoque',
                              erro: campo.errorText,
                              itens: [
                                for (final e in estoques)
                                  DropdownMenuItem(
                                    value: e.id,
                                    child: Text(
                                      e.ativo ? e.nome : '${e.nome} (inativo)',
                                    ),
                                  ),
                              ],
                              onChanged: (v) {
                                setState(() => _estoqueId = v);
                                campo.didChange(v);
                              },
                            ),
                          ),
                          TextFormField(
                            controller: _localizacao,
                            maxLength: 150,
                            decoration: const InputDecoration(
                              labelText: 'Localização dentro do estoque',
                              counterText: '',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'A transferência preserva o estoque original das leituras e alertas anteriores.',
                        style: TextStyle(color: c.textoSuave, fontSize: 13),
                      ),
                    ],
                  ),
                  GrupoCampos(
                    titulo: 'Limites ambientais',
                    children: [
                      Text(
                        'Informe os limites na unidade do tipo escolhido. Campo vazio desativa '
                        'aquele limite. Valores iguais ao limite permanecem na faixa permitida.',
                        style: TextStyle(
                          color: c.texto,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                            color: c.textoSuave,
                            fontSize: 13,
                            height: 1.5,
                          ),
                          children: const [
                            TextSpan(text: 'Os limites '),
                            TextSpan(
                              text: 'não são preenchidos automaticamente',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text:
                                  ': defina-os conforme o produto armazenado e o ambiente '
                                  '(especificação do fabricante, bula, norma aplicável ou '
                                  'política do estoque).',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      LinhaResponsiva(
                        larguraMinima: 150,
                        filhos: [
                          campoLimite('Crítico inferior', _criticoMin),
                          campoLimite('Atenção inferior', _atencaoMin),
                          campoLimite('Atenção superior', _atencaoMax),
                          campoLimite('Crítico superior', _criticoMax),
                        ],
                      ),
                    ],
                  ),
                  GrupoCampos(
                    titulo: 'Status e comunicação',
                    children: [
                      LinhaResponsiva(
                        filhos: [
                          CampoSelecao<StatusSensor>(
                            rotulo: 'Status *',
                            valor: _status,
                            itens: [
                              for (final s in StatusSensor.values)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(s.label),
                                ),
                            ],
                            onChanged: (v) => setState(
                              () => _status = v ?? StatusSensor.ativo,
                            ),
                          ),
                          TextFormField(
                            controller: _intervalo,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText:
                                  'Prazo sem leitura para perder comunicação (segundos) *',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                            validator: (v) {
                              final n = int.tryParse((v ?? '').trim());
                              return (n == null || n < 1 || n > 86400)
                                  ? 'Informe de 1 a 86400 segundos.'
                                  : null;
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      BotaoPrincipal(
                        texto: 'Salvar sensor',
                        ocupado: _salvando,
                        aoPressionar: () => _salvar(estoques),
                      ),
                      BotaoCancelar(padrao: padraoVoltar),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_editando && _sensor != null && _sensor!.ativo)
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
                const TextoAuxiliarPerigo(
                  'Desativar interrompe o recebimento de leituras e preserva o histórico. '
                  'A exclusão definitiva (só para sensores sem leituras nem alertas) é feita '
                  'pelo sistema web.',
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () =>
                      abrir(context, '/sensores/${widget.id}/desativar'),
                  child: const Text('Desativar sensor'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Texto de apoio das áreas de "Desativar".
class TextoAuxiliarPerigo extends StatelessWidget {
  const TextoAuxiliarPerigo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: TextStyle(
        color: context.cores.textoSuave,
        fontSize: 13.5,
        height: 1.5,
      ),
    );
  }
}
