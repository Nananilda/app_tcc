import 'package:flutter/material.dart';

import '../models/alerta.dart';
import '../models/estoque.dart';
import '../models/sensor.dart';
import '../theme/cores.dart';

/// Tom (cor) de um [StatusBadge].
enum TomBadge { sucesso, erro, alerta, info, neutro }

/// Etiqueta colorida em forma de pílula — equivale à classe `.badge` do web,
/// com as mesmas cores por significado:
/// - verde: normal, online, ativo;
/// - âmbar: atenção, sem comunicação, comunicação parcial;
/// - vermelho: crítico;
/// - cinza: inativo, indisponível, informativo, resolvido.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.texto,
    required this.tom,
    this.solido = false,
    this.tracejado = false,
  });

  /// Situação cadastral: ativo (verde) ou inativo (cinza).
  const StatusBadge.ativo({
    super.key,
    required bool ativo,
    String? textoAtivo,
    String? textoInativo,
  }) : texto = ativo ? (textoAtivo ?? 'Ativo') : (textoInativo ?? 'Inativo'),
       tom = ativo ? TomBadge.sucesso : TomBadge.neutro,
       solido = false,
       tracejado = false;

  /// Gravidade de um alerta.
  StatusBadge.severidade(Severidade severidade, {super.key})
    : texto = severidade.label,
      tom = switch (severidade) {
        Severidade.critico => TomBadge.erro,
        Severidade.atencao => TomBadge.alerta,
        Severidade.info => TomBadge.neutro,
      },
      solido = false,
      tracejado = false;

  /// Etapa do atendimento de um alerta ("Pendente" em destaque, como no web).
  StatusBadge.statusAlerta(StatusAlerta status, {super.key})
    : texto = status.label,
      tom = switch (status) {
        StatusAlerta.pendente => TomBadge.alerta,
        StatusAlerta.reconhecido => TomBadge.info,
        StatusAlerta.normalizado => TomBadge.sucesso,
        StatusAlerta.resolvido => TomBadge.neutro,
      },
      solido = status == StatusAlerta.pendente,
      tracejado = false;

  /// Comunicação de um sensor (`online`, `sem_comunicacao`, `inativo`).
  StatusBadge.comunicacao(String comunicacao, {super.key, String? texto})
    : texto = texto ?? rotuloComunicacao(comunicacao),
      tom = switch (comunicacao) {
        'online' => TomBadge.sucesso,
        'inativo' => TomBadge.neutro,
        _ => TomBadge.alerta,
      },
      solido = false,
      tracejado = false;

  /// Situação ambiental de uma leitura (`normal`, `atencao`, `critico`).
  StatusBadge.situacao(String? situacao, {super.key, String? prefixo})
    : texto = '${prefixo ?? ''}${rotuloSituacao(situacao)}',
      tom = switch (situacao) {
        'critico' => TomBadge.erro,
        'atencao' => TomBadge.alerta,
        'normal' => TomBadge.sucesso,
        _ => TomBadge.neutro,
      },
      solido = false,
      tracejado = false;

  /// Condição ambiental de um estoque.
  StatusBadge.condicao(CondicaoAmbiental condicao, {super.key})
    : texto = condicao.label,
      tom = switch (condicao) {
        CondicaoAmbiental.normal => TomBadge.sucesso,
        CondicaoAmbiental.atencao => TomBadge.alerta,
        CondicaoAmbiental.critico => TomBadge.erro,
        CondicaoAmbiental.indisponivel => TomBadge.neutro,
      },
      solido = false,
      tracejado = condicao == CondicaoAmbiental.indisponivel;

  /// Comunicação dos sensores de um estoque.
  StatusBadge.estadoComunicacao(
    EstadoComunicacao estado, {
    super.key,
    String? texto,
  }) : texto = texto ?? estado.label,
       tom = switch (estado) {
         EstadoComunicacao.todosOnline => TomBadge.sucesso,
         EstadoComunicacao.parcial => TomBadge.alerta,
         EstadoComunicacao.semComunicacao => TomBadge.alerta,
         EstadoComunicacao.semSensores => TomBadge.neutro,
       },
       solido = false,
       tracejado = estado == EstadoComunicacao.semSensores;

  final String texto;
  final TomBadge tom;

  /// Fundo cheio (destaque máximo, como "Pendente").
  final bool solido;

  /// Borda tracejada (estados "sem dados": indisponível, sem sensores).
  final bool tracejado;

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final (fundo, letra) = switch (tom) {
      TomBadge.sucesso => (c.sucessoFundo, c.sucesso),
      TomBadge.erro => (c.erroFundo, c.erro),
      TomBadge.alerta => (c.alertaFundo, c.alerta),
      TomBadge.info => (c.infoFundo, c.link),
      TomBadge.neutro => (c.fundoCardAlt, c.textoSuave),
    };
    final escuro = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: solido ? letra : fundo,
        borderRadius: BorderRadius.circular(100),
        border: tracejado
            ? Border.all(color: c.bordaForte)
            : (tom == TomBadge.neutro ? Border.all(color: c.borda) : null),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: solido ? (escuro ? c.fundo : Colors.white) : letra,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
      ),
    );
  }
}
