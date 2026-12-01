import 'alerta.dart';
import 'sensor.dart';

/// Data no formato da API (`AAAA-MM-DD`).
String dataApi(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Filtros combinados da página de alertas (os mesmos do web).
class FiltroAlertas {
  final int? estoqueId;
  final int? sensorId;
  final Severidade? severidade;
  final StatusAlerta? status;
  final DateTime? dataInicial;
  final DateTime? dataFinal;

  const FiltroAlertas({
    this.estoqueId,
    this.sensorId,
    this.severidade,
    this.status,
    this.dataInicial,
    this.dataFinal,
  });

  bool get vazio =>
      estoqueId == null &&
      sensorId == null &&
      severidade == null &&
      status == null &&
      dataInicial == null &&
      dataFinal == null;
}

/// Filtros do relatório de qualidade ambiental.
class FiltroRelatorio {
  final DateTime inicio;
  final DateTime fim;
  final TipoSensor? tipo;
  final double? valorMin;
  final double? valorMax;
  final int? estoqueId;
  final int? sensorId;

  const FiltroRelatorio({
    required this.inicio,
    required this.fim,
    this.tipo,
    this.valorMin,
    this.valorMax,
    this.estoqueId,
    this.sensorId,
  });

  /// Últimos 7 dias (o padrão do relatório web).
  factory FiltroRelatorio.ultimaSemana({int? estoqueId, int? sensorId}) {
    final hoje = DateTime.now();
    final fim = DateTime(hoje.year, hoje.month, hoje.day);
    return FiltroRelatorio(
      inicio: fim.subtract(const Duration(days: 7)),
      fim: fim,
      estoqueId: estoqueId,
      sensorId: sensorId,
    );
  }
}
