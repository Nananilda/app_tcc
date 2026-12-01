import 'package:app_tcc/widgets/grafico_serie.dart';
import 'package:flutter_test/flutter_test.dart';

/// Marcas do eixo de tempo dos gráficos: horários "redondos", no máximo cinco.
void main() {
  test('períodos curtos usam horas redondas', () {
    expect(
      intervaloDoTempo(const Duration(minutes: 20)),
      const Duration(minutes: 5),
    );
    expect(
      intervaloDoTempo(const Duration(hours: 4)),
      const Duration(hours: 1),
    );
    expect(
      intervaloDoTempo(const Duration(hours: 24)),
      const Duration(hours: 6),
    );
  });

  test('períodos longos usam dias', () {
    expect(intervaloDoTempo(const Duration(days: 3)), const Duration(days: 1));
    expect(intervaloDoTempo(const Duration(days: 30)), const Duration(days: 7));
    expect(
      intervaloDoTempo(const Duration(days: 400)),
      const Duration(days: 30),
    );
  });
}
