import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/alerta.dart';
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
import '../../widgets/tabela_dados.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Novo alerta (somente administrador) — equivale a novo_alerta.php: alerta
/// manual, registro de leitura (o servidor cria o alerta automático se o
/// valor passar de um limite) e a tabela com os limites de cada sensor.
class NovoAlertaScreen extends StatefulWidget {
  const NovoAlertaScreen({super.key});

  @override
  State<NovoAlertaScreen> createState() => _NovoAlertaScreenState();
}

class _NovoAlertaScreenState extends State<NovoAlertaScreen> {
  // Alerta manual
  Sensor? _sensorAlerta;
  Severidade _severidade = Severidade.atencao;
  final _valorAlerta = TextEditingController();
  final _mensagem = TextEditingController();
  bool _criando = false;

  // Registrar leitura
  Sensor? _sensorLeitura;
  final _valorLeitura = TextEditingController();
  bool _registrando = false;

  ResultadoOperacao? _resultado;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().carregarSensores();
  }

  @override
  void dispose() {
    _valorAlerta.dispose();
    _mensagem.dispose();
    _valorLeitura.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    setState(() => _criando = true);
    final r = await context.read<AppState>().criarAlerta(
      sensor: _sensorAlerta,
      severidade: _severidade,
      mensagem: _mensagem.text,
      valor: _valorAlerta.text,
    );
    if (!mounted) return;
    setState(() => _criando = false);
    if (r.temErro) {
      setState(() => _resultado = r);
      return;
    }
    // Alerta criado: volta à listagem com a mensagem (como o web).
    voltar(context, padrao: '/alertas', mensagem: r.mensagem);
  }

  Future<void> _registrar() async {
    setState(() => _registrando = true);
    final r = await context.read<AppState>().registrarLeitura(
      sensor: _sensorLeitura,
      valor: _valorLeitura.text,
    );
    if (!mounted) return;
    setState(() {
      _registrando = false;
      _resultado = r;
      if (!r.temErro) _valorLeitura.clear();
    });
    // A tabela de sensores mostra a última leitura: atualiza.
    if (!r.temErro) context.read<AppState>().carregarSensores();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final sensores = app.sensores;
    final ativos = sensores.where((s) => s.ativo).toList();

    DropdownMenuItem<Sensor> item(Sensor s) => DropdownMenuItem(
      value: s,
      child: Text(
        '${s.nome} · ${s.estoqueNome ?? ''}',
        overflow: TextOverflow.ellipsis,
      ),
    );

    return TelaPadrao(
      modulo: ModuloAkron.alertas,
      tituloPagina: 'Novo alerta',
      children: [
        const CabecalhoPagina(
          titulo: 'Novo alerta',
          subtitulo:
              'Crie um alerta manualmente ou registre uma leitura para ver os alertas automáticos em ação.',
          modulo: ModuloAkron.alertas,
        ),
        AreaFeedback(resultado: _resultado),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Adicionar alerta manualmente'),
              LinhaResponsiva(
                larguraMinima: 200,
                filhos: [
                  CampoSelecao<Sensor>(
                    rotulo: 'Sensor *',
                    valor: sensores.contains(_sensorAlerta)
                        ? _sensorAlerta
                        : null,
                    dica: 'Selecione o sensor que gerará o alerta',
                    itens: [for (final s in sensores) item(s)],
                    onChanged: (v) => setState(() => _sensorAlerta = v),
                  ),
                  CampoSelecao<Severidade>(
                    rotulo: 'Gravidade *',
                    valor: _severidade,
                    itens: [
                      for (final s in Severidade.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) =>
                        setState(() => _severidade = v ?? Severidade.atencao),
                  ),
                  TextField(
                    controller: _valorAlerta,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Valor medido (opcional)',
                      hintText: 'Ex: 36,5',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _mensagem,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Mensagem * (3 a 200 caracteres)',
                  hintText: 'Ex: Verificar a vedação da porta do estoque',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  BotaoPrincipal(
                    texto: 'Criar alerta',
                    ocupado: _criando,
                    aoPressionar: _criar,
                  ),
                  const BotaoCancelar(padrao: '/alertas'),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao(
                'Alertas automáticos: registrar leitura',
                espacoAbaixo: 8,
              ),
              Text(
                'Cada leitura enviada por um sensor é comparada com os limites abaixo. Se '
                'passar de algum, o alerta é criado sozinho (mantendo uma ocorrência por '
                'irregularidade contínua). Este formulário simula o envio de uma leitura, '
                'para testar os limites.',
                style: TextStyle(
                  color: c.textoSuave,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              LinhaResponsiva(
                larguraMinima: 220,
                filhos: [
                  CampoSelecao<Sensor>(
                    rotulo: 'Sensor ativo *',
                    valor: ativos.contains(_sensorLeitura)
                        ? _sensorLeitura
                        : null,
                    dica: 'Selecione o sensor que receberá a leitura',
                    itens: [for (final s in ativos) item(s)],
                    onChanged: (v) => setState(() => _sensorLeitura = v),
                  ),
                  TextField(
                    controller: _valorLeitura,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Valor da leitura *',
                      hintText: 'Ex: 36,5',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                    ),
                    onSubmitted: (_) => _registrar(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              BotaoPrincipal(
                texto: 'Registrar leitura',
                ocupado: _registrando,
                aoPressionar: _registrar,
              ),
            ],
          ),
        ),
        SectionCard(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloCartao('Limites dos alertas automáticos'),
              if (sensores.isEmpty)
                const TextoVazio('Nenhum sensor cadastrado.')
              else
                TabelaDados(
                  colunas: const ['Sensor / estoque', 'Atenção', 'Crítico'],
                  linhas: [
                    for (final s in sensores)
                      [
                        Text('${s.nome} · ${s.estoqueNome ?? ''}'),
                        Text(
                          s.limites.descricaoNivel(
                            critico: false,
                            unidade: s.tipo.unidade,
                          ),
                        ),
                        Text(
                          s.limites.descricaoNivel(
                            critico: true,
                            unidade: s.tipo.unidade,
                          ),
                        ),
                      ],
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                'Para ajustar os limites, acesse a edição do sensor em Gestão de sensores.',
                style: TextStyle(color: c.textoSuave, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
