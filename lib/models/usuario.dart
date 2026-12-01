import 'dart:convert';
import 'dart:typed_data';

/// Perfil de acesso (ENUM `usuario.tipo`). Os rótulos são os do sistema web
/// (`rotuloTipoUsuario()`): "Administrador" e "Usuário".
enum TipoUsuario {
  admin('admin', 'Administrador'),
  usuario('usuario', 'Usuário');

  final String chave;
  final String label;

  const TipoUsuario(this.chave, this.label);

  static TipoUsuario porChave(String? chave) {
    return TipoUsuario.values.firstWhere(
      (t) => t.chave == chave,
      orElse: () => TipoUsuario.usuario,
    );
  }
}

/// Situação da conta (ENUM `usuario.status`).
enum StatusConta {
  ativo('ativo', 'Ativo'),
  inativo('inativo', 'Inativo');

  final String chave;
  final String label;

  const StatusConta(this.chave, this.label);

  static StatusConta porChave(String? chave) {
    return StatusConta.values.firstWhere(
      (s) => s.chave == chave,
      orElse: () => StatusConta.ativo,
    );
  }
}

/// Converte a URL de dados (`data:image/png;base64,...`) devolvida pela API.
Uint8List? bytesDaFoto(Object? bruto) {
  if (bruto is! String || !bruto.startsWith('data:') || !bruto.contains(',')) {
    return null;
  }
  try {
    return base64Decode(bruto.substring(bruto.indexOf(',') + 1));
  } on FormatException {
    return null;
  }
}

/// Usuário do sistema (linha da tabela `usuario`). Não guarda senha/hash no
/// cliente — a API nunca devolve esse campo.
class Usuario {
  final int id;
  final String nome;
  final String login;
  final TipoUsuario tipo;
  final StatusConta status;
  final DateTime criadoEm;

  /// Estoques que o usuário comum pode consultar (o administrador vê todos,
  /// independentemente desta lista).
  final List<int> estoqueIds;

  /// Foto do perfil (PNG), ou nulo para o avatar com a inicial do nome.
  final Uint8List? foto;

  /// Administrador principal: protegido contra edição/desativação por outros.
  final bool administradorPrincipal;

  /// Preferência de tema salva na conta: `claro`, `escuro` ou `automatico`.
  final String tema;

  Usuario({
    required this.id,
    required this.nome,
    required this.login,
    required this.tipo,
    this.status = StatusConta.ativo,
    DateTime? criadoEm,
    this.estoqueIds = const [],
    this.foto,
    this.administradorPrincipal = false,
    this.tema = 'automatico',
  }) : criadoEm = criadoEm ?? DateTime.now();

  bool get ehAdmin => tipo == TipoUsuario.admin;
  bool get ativo => status == StatusConta.ativo;

  /// Primeira letra do nome, para o avatar sem foto.
  String get inicial {
    final limpo = nome.trim();
    return limpo.isEmpty ? 'U' : limpo.characters.first.toUpperCase();
  }

  Usuario copiar({
    String? nome,
    TipoUsuario? tipo,
    StatusConta? status,
    List<int>? estoqueIds,
    Uint8List? foto,
    bool removerFoto = false,
    String? tema,
  }) {
    return Usuario(
      id: id,
      nome: nome ?? this.nome,
      login: login,
      tipo: tipo ?? this.tipo,
      status: status ?? this.status,
      criadoEm: criadoEm,
      estoqueIds: estoqueIds ?? this.estoqueIds,
      foto: removerFoto ? null : (foto ?? this.foto),
      administradorPrincipal: administradorPrincipal,
      tema: tema ?? this.tema,
    );
  }

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: int.parse(json['id'].toString()),
      nome: '${json['nome'] ?? ''}',
      login: '${json['login'] ?? ''}',
      tipo: TipoUsuario.porChave(json['tipo'] as String?),
      status: StatusConta.porChave(json['status'] as String?),
      criadoEm: json['criado_em'] != null
          ? DateTime.tryParse(json['criado_em'].toString()) ?? DateTime.now()
          : DateTime.now(),
      estoqueIds: [
        for (final v in (json['estoque_ids'] as List? ?? []))
          if (int.tryParse('$v') != null) int.parse('$v'),
      ],
      foto: bytesDaFoto(json['foto']),
      administradorPrincipal:
          json['administrador_principal'] == true ||
          '${json['administrador_principal']}' == '1',
      tema: '${json['tema'] ?? 'automatico'}',
    );
  }
}

extension on String {
  /// Caracteres "visíveis" (sem depender do pacote characters).
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
