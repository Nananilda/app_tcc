import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/filtros.dart';
import '../../models/sensor.dart';
import '../../navegacao/modulos.dart';
import '../../navegacao/navegacao.dart';
import '../../state/app_state.dart';
import '../../theme/cores.dart';
import '../../widgets/cabecalho_pagina.dart';
import '../../widgets/feedback_box.dart';
import '../../widgets/grade.dart';
import '../../widgets/historico_entidade.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tela_padrao.dart';
import '../../widgets/titulos.dart';

/// Detalhes de um sensor — equivale a sensores/detalhes.php: identificação,
/// comunicação (com a origem do último dado), limites ambientais e histórico.
class SensorDetalhesScreen extends StatefulWidget {
  const SensorDetalhesScreen({super.key, required this.id});

  final int id;

  @override
  State<SensorDetalhesScreen> createState() => _SensorDetalhesScreenState();
}

class _SensorDetalhesScreenState extends State<SensorDetalhesScreen> {
  Sensor? _sensor;
  String? _origem;
  String? _erro;
  String? _mensagem;
  bool _carregando = true;
  int _versao = 0; // recria o histórico depois de uma edição

  @override
  void initState() {
    super.initState();
    _mensagem = context.read<AppState>().consumirMensagem();
    _carregar();
  }

  Future<void> _carregar() async {
    final app = context.read<AppState>();
    final r = await app.buscarSensor(widget.id);
    String? origem;
    if (r.ok) {
      // Origem do dado da última leitura (a mais recente do histórico).
      final h = await app.carregarRelatorio(_filtroDoSensor(), porPagina: 25);
      if (h.ok && h.dados!.leituras.isNotEmpty) {
        origem = h.dados!.leituras.first.origem;
      }
    }
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _sensor = r.dados;
      _erro = r.erro;
      _origem = origem;
    });
  }

  FiltroRelatorio _filtroDoSensor() {
    final hoje = DateTime.now();
    return FiltroRelatorio(
      inicio: inicioDoHistorico,
      fim: DateTime(hoje.year, hoje.month, hoje.day),
      sensorId: widget.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.cores;
    final s = _sensor;
    final data = DateFormat('dd/MM/yyyy HH:mm:ss');

    if (s == null) {
      return TelaPadrao(
        modulo: ModuloAkron.consulta,
        tituloPagina: _carregando ? 'Sensor' : 'Sensor indisponível',
        children: [
          if (_carregando)
            const LinearProgressIndicator(minHeight: 2)
          else ...[
            const CabecalhoPagina(
              titulo: 'Sensor indisponível',
              subtitulo: 'Sensor inexistente ou sem permissão de acesso.',
              modulo: ModuloAkron.consulta,
              acoes: [
                BotaoVoltar(padrao: '/sensores', rotulo: 'Voltar aos sensores'),
              ],
            ),
            if (_erro != null) FeedbackBox.erros([_erro!]),
          ],
        ],
      );
    }

    final unidade = s.tipo.unidade;
    String limite(double? v) =>
        v == null ? 'Não configurado' : formatarComUnidade(v, unidade);

    return TelaPadrao(
      modulo: ModuloAkron.consulta,
      tituloPagina: s.nome,
      aoAtualizar: _carregar,
      children: [
        CabecalhoPagina(
          titulo: s.nome,
          subtitulo: s.tipo.rotuloComUnidade,
          modulo: ModuloAkron.consulta,
          acoes: [
            BotaoVoltar(
              padrao: '/sensores?estoque_id=${s.estoqueId}',
              rotulo: 'Voltar aos sensores',
            ),
            if (app.ehAdmin)
              ElevatedButton(
                onPressed: () async {
                  final msg = await abrir(context, '/sensores/${s.id}/editar');
                  if (!mounted) return;
                  if (msg != null) setState(() => _mensagem = msg);
                  setState(() => _versao++);
                  _carregar();
                },
                child: const Text('Editar sensor'),
              ),
          ],
        ),
        FeedbackBox.sucesso(_mensagem),
        GradeResponsiva(
          larguraMinima: 280,
          maximoColunas: 3,
          filhos: [
            SectionCard(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TituloCartao('Identificação'),
                  LinhaDado(
                    rotulo: 'Estoque',
                    larguraRotulo: 110,
                    valor: InkWell(
                      onTap: () => abrir(context, '/estoques/${s.estoqueId}'),
                      child: Text(
                        s.estoqueNome ?? 'Estoque ${s.estoqueId}',
                        style: TextStyle(
                          color: c.link,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  LinhaDado(
                    rotulo: 'Tipo de medição',
                    larguraRotulo: 110,
                    texto: s.tipo.rotuloComUnidade,
                  ),
                  LinhaDado(
                    rotulo: 'Localização',
                    larguraRotulo: 110,
                    texto: s.localizacao ?? 'Não informada',
                  ),
                  LinhaDado(
                    rotulo: 'Situação cadastral',
                    larguraRotulo: 110,
                    valor: StatusBadge.ativo(ativo: s.ativo),
                  ),
                  const SizedBox(height: 8),
                  const TextoAuxiliar(
                    'Ativo significa habilitado no sistema; inativo significa desativado administrativamente.',
                  ),
                ],
              ),
            ),
            SectionCard(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TituloCartao('Comunicação'),
                  LinhaDado(
                    rotulo: 'Situação',
                    larguraRotulo: 110,
                    valor: StatusBadge.comunicacao(
                      s.comunicacao,
                      texto: s.comunicacao == 'inativo'
                          ? 'Monitoramento desativado'
                          : null,
                    ),
                  ),
                  LinhaDado(
                    rotulo: 'Prazo para novo envio',
                    larguraRotulo: 110,
                    texto: '${s.intervaloComunicacao} segundos',
                  ),
                  LinhaDado(
                    rotulo: 'Última leitura',
                    larguraRotulo: 110,
                    valor: Text(
                      s.ultimoValor == null
                          ? 'Sem leitura'
                          : formatarComUnidade(s.ultimoValor!, unidade),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: c.texto,
                      ),
                    ),
                  ),
                  LinhaDado(
                    rotulo: 'Recebida em',
                    larguraRotulo: 110,
                    valor: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          s.ultimaLeitura == null
                              ? 'Aguardando a primeira leitura.'
                              : data.format(s.ultimaLeitura!),
                          style: TextStyle(color: c.texto),
                        ),
                        if (s.ultimoValor != null && !s.online)
                          const StatusBadge(
                            texto: 'Desatualizada',
                            tom: TomBadge.alerta,
                          ),
                      ],
                    ),
                  ),
                  LinhaDado(
                    rotulo: 'Origem do dado',
                    larguraRotulo: 110,
                    texto: _origem == null
                        ? 'Sem leituras'
                        : rotuloOrigem(_origem),
                  ),
                ],
              ),
            ),
            SectionCard(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TituloCartao('Limites ambientais', espacoAbaixo: 8),
                  const TextoAuxiliar(
                    'Limites configurados para este sensor pelo administrador. Não são '
                    'recomendações técnicas universais: devem refletir o produto e o '
                    'ambiente monitorados.',
                  ),
                  const SizedBox(height: 12),
                  _Nivel(
                    titulo: 'Atenção',
                    cor: c.alerta,
                    inferior: limite(s.limites.atencaoMin),
                    superior: limite(s.limites.atencaoMax),
                  ),
                  const SizedBox(height: 12),
                  _Nivel(
                    titulo: 'Crítico',
                    cor: c.erro,
                    inferior: limite(s.limites.criticoMin),
                    superior: limite(s.limites.criticoMax),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        OutlinedButton(
          onPressed: () => abrir(context, '/graficos?sensor_id=${s.id}'),
          child: const Text('Monitoramento'),
        ),
        const SizedBox(height: 18),
        HistoricoEntidade(
          key: ValueKey('historico-sensor-${s.id}-$_versao'),
          sensorId: s.id,
          tipo: s.tipo,
          nomeArquivo: 'sensor-${s.id}',
        ),
      ],
    );
  }
}

class _Nivel extends StatelessWidget {
  const _Nivel({
    required this.titulo,
    required this.cor,
    required this.inferior,
    required this.superior,
  });

  final String titulo;
  final Color cor;
  final String inferior;
  final String superior;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final estilo = TextStyle(color: c.texto, fontSize: 13.5, height: 1.6);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: cor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(fontWeight: FontWeight.w700, color: c.texto),
          ),
          Text('Inferior: $inferior', style: estilo),
          Text('Superior: $superior', style: estilo),
        ],
      ),
    );
  }
}
