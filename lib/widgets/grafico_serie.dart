import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/leitura.dart';
import '../models/sensor.dart';
import '../theme/cores.dart';

/// Cores das linhas: a primeira vem do tema; as demais distinguem os sensores.
List<Color> paletaSensores(AkronCores c) => [
  c.graficoLinha,
  const Color(0xFFD69A1F),
  const Color(0xFFC2313F),
  const Color(0xFF2E9E6B),
  const Color(0xFF8E5BD6),
  const Color(0xFF3B9BC8),
];

/// Divide a lista de um sensor em trechos contínuos: um ponto com
/// `lacunaAntes` inicia outro trecho (não se liga o que a lacuna separa).
List<List<Leitura>> trechosContinuos(List<Leitura> pontos) {
  final trechos = <List<Leitura>>[];
  for (final p in pontos) {
    if (trechos.isEmpty || p.lacunaAntes) trechos.add([]);
    trechos.last.add(p);
  }
  return trechos;
}

/// Gráfico de linha de uma série (um tipo de medição): UMA linha por sensor,
/// eixo X em tempo real, linhas tracejadas nos limites de atenção (âmbar) e
/// crítico (vermelho) e nenhum traço ligando pontos separados por lacuna de
/// comunicação — as mesmas regras do monitoramento web.
class GraficoSerie extends StatelessWidget {
  const GraficoSerie({
    super.key,
    required this.serie,
    required this.unidade,
    this.altura = 300,
    this.mostrarLegenda = true,
  });

  final SerieLeituras serie;
  final String unidade;
  final double altura;
  final bool mostrarLegenda;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    if (serie.pontos.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'Nenhuma leitura no período selecionado.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textoSuave),
          ),
        ),
      );
    }
    final cores = paletaSensores(c);
    final porSensor = serie.porSensor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mostrarLegenda)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final (i, entrada) in porSensor.entries.indexed)
                  _ItemLegenda(
                    cor: cores[i % cores.length],
                    texto: [
                      entrada.value.first.sensorNome ?? 'Sensor ${entrada.key}',
                      if (entrada.value.first.estoqueNome != null)
                        entrada.value.first.estoqueNome!,
                    ].join(' · '),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: altura,
          child: _Linhas(serie: serie, unidade: unidade, cores: cores),
        ),
      ],
    );
  }
}

class _ItemLegenda extends StatelessWidget {
  const _ItemLegenda({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 10,
          decoration: BoxDecoration(
            color: cor.withValues(alpha: 0.18),
            border: Border.all(color: cor, width: 1.5),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            style: TextStyle(fontSize: 11.5, color: context.cores.textoSuave),
          ),
        ),
      ],
    );
  }
}

class _Linhas extends StatelessWidget {
  const _Linhas({
    required this.serie,
    required this.unidade,
    required this.cores,
  });

  final SerieLeituras serie;
  final String unidade;
  final List<Color> cores;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;

    // Cada trecho contínuo de cada sensor vira uma linha do gráfico.
    final trechos = <List<Leitura>>[];
    final corDoTrecho = <Color>[];
    final limitesAtencao = <double>{};
    final limitesCriticos = <double>{};
    var indiceSensor = 0;
    for (final lista in serie.porSensor.values) {
      final cor = cores[indiceSensor++ % cores.length];
      for (final t in trechosContinuos(lista)) {
        trechos.add(t);
        corDoTrecho.add(cor);
      }
      // Limites vigentes na leitura mais recente de cada sensor.
      final l = lista.last.limites;
      limitesAtencao.addAll([?l.atencaoMin, ?l.atencaoMax]);
      limitesCriticos.addAll([?l.criticoMin, ?l.criticoMax]);
    }
    double xDe(Leitura l) => l.lidoEm.millisecondsSinceEpoch.toDouble();

    final todos = serie.pontos;
    final valores = [
      ...todos.map((l) => l.valor),
      ...limitesAtencao,
      ...limitesCriticos,
    ];
    final menor = valores.reduce(math.min);
    final maior = valores.reduce(math.max);
    // Eixo X: a janela consultada quando ela é curta (6 h a 7 dias, como no
    // monitoramento: mostra também o trecho sem leituras); em períodos longos
    // ("todo o histórico"), a extensão real dos dados.
    final xs = todos.map(xDe);
    var minX = xs.reduce(math.min);
    var maxX = xs.reduce(math.max);
    final ji = serie.janelaInicio, jf = serie.janelaFim;
    if (ji != null &&
        jf != null &&
        jf.difference(ji) <= const Duration(days: 8)) {
      minX = math.min(minX, ji.millisecondsSinceEpoch.toDouble());
      maxX = math.max(maxX, jf.millisecondsSinceEpoch.toDouble());
    }
    if (maxX <= minX) maxX = minX + 60000; // um só instante: abre 1 minuto

    // Limites e intervalo do eixo Y "redondos": o mínimo e o máximo caem em
    // linhas da grade, então nenhum rótulo se sobrepõe a outro.
    final passo = passoDoEixo(maior - menor);
    final minY = (menor / passo).floor() * passo - (menor == maior ? passo : 0);
    final maxY = (maior / passo).ceil() * passo + (menor == maior ? passo : 0);

    final duracao = Duration(milliseconds: (maxX - minX).round());
    final soDatas = duracao.inHours > 30;
    final rotuloX = DateFormat(soDatas ? 'dd/MM/yyyy' : 'HH:mm');
    final rotuloDica = DateFormat('dd/MM/yyyy HH:mm:ss');
    final numero = NumberFormat('#,##0.##', 'pt_BR');
    final estiloEixo = TextStyle(color: c.graficoTexto, fontSize: 10.5);
    final intervaloX = soDatas
        ? const Duration(days: 1).inMilliseconds.toDouble() *
              math.max(1, (duracao.inDays / 4).ceil())
        : (maxX - minX) / 4;

    HorizontalLine linhaLimite(double y, Color cor) => HorizontalLine(
      y: y,
      color: cor,
      strokeWidth: 1.2,
      dashArray: const [6, 4],
    );

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          horizontalInterval: passo,
          verticalInterval: intervaloX,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: c.graficoGrade, strokeWidth: 1),
          getDrawingVerticalLine: (_) =>
              FlLine(color: c.graficoGrade, strokeWidth: 1),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            for (final y in limitesAtencao) linhaLimite(y, c.graficoAtencao),
            for (final y in limitesCriticos) linhaLimite(y, c.graficoCritico),
          ],
        ),
        borderData: FlBorderData(
          show: true,
          border: Border(
            left: BorderSide(color: c.graficoGrade),
            bottom: BorderSide(color: c.graficoGrade),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            axisNameWidget: Text(unidade, style: estiloEixo),
            axisNameSize: 16,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: passo,
              getTitlesWidget: (valor, meta) => SideTitleWidget(
                meta: meta,
                child: Text(numero.format(valor), style: estiloEixo),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: intervaloX,
              // Só os rótulos do intervalo: o mínimo e o máximo do eixo caem
              // em horários "quebrados" e se sobreporiam aos vizinhos.
              minIncluded: false,
              maxIncluded: false,
              getTitlesWidget: (valor, meta) {
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    rotuloX.format(
                      DateTime.fromMillisecondsSinceEpoch(valor.toInt()),
                    ),
                    style: estiloEixo,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => c.fundoCardAlt,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (toques) => [
              for (final toque in toques)
                () {
                  final l = trechos[toque.barIndex][toque.spotIndex];
                  return LineTooltipItem(
                    '${numero.format(toque.y)} $unidade\n',
                    TextStyle(
                      color: c.texto,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    children: [
                      TextSpan(
                        text:
                            '${l.sensorNome ?? 'Sensor'} · ${rotuloDica.format(l.lidoEm)}'
                            '${l.media ? '\nMédia de ${l.amostras} leituras' : ''}',
                        style: TextStyle(
                          color: c.textoSuave,
                          fontWeight: FontWeight.w400,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        ),
        lineBarsData: [
          for (var i = 0; i < trechos.length; i++)
            LineChartBarData(
              spots: [for (final l in trechos[i]) FlSpot(xDe(l), l.valor)],
              // Sem curva: suavizar sugeriria valores que ninguém mediu.
              isCurved: false,
              color: corDoTrecho[i],
              barWidth: 2,
              // Trecho curto (isolado por lacunas) fica visível com pontos.
              dotData: FlDotData(
                show: trechos[i].length <= 2 || todos.length <= 40,
                getDotPainter: (spot, _, barra, indice) {
                  final media = trechos[i][indice].media;
                  return media
                      ? FlDotSquarePainter(
                          size: 6,
                          color: corDoTrecho[i],
                          strokeWidth: 0,
                        )
                      : FlDotCirclePainter(
                          radius: 2.6,
                          color: corDoTrecho[i],
                          strokeWidth: 0,
                        );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Intervalo "redondo" (1, 2, 5 × 10ⁿ) para que o eixo Y tenha cerca de cinco
/// divisões. [faixa] é a diferença entre o maior e o menor valor.
double passoDoEixo(double faixa) {
  if (faixa <= 0) return 1;
  final bruto = faixa / 5;
  final potencia = math
      .pow(10, (math.log(bruto) / math.ln10).floor())
      .toDouble();
  final fracao = bruto / potencia;
  final multiplo = fracao <= 1 ? 1 : (fracao <= 2 ? 2 : (fracao <= 5 ? 5 : 10));
  return multiplo * potencia;
}

/// Texto da legenda do gráfico, como no web.
String legendaDoGrafico({bool historico = false}) => historico
    ? 'Médias por intervalo e limites registrados no momento da leitura.'
    : 'Pontos redondos: leituras individuais. Quadrados: média de um intervalo. '
          'Linhas tracejadas: limites de atenção (âmbar) e críticos (vermelho). '
          'Períodos sem leituras não são ligados. Toque em um ponto para ver o horário exato.';

/// Rótulo do tipo com unidade para títulos de gráficos ("Temperatura (°C)").
String tituloDoTipo(TipoSensor tipo) => tipo.rotuloComUnidade;
