import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/cores.dart';

/// Avatar redondo do usuário: a foto do perfil ou, sem foto, a inicial do
/// nome (como `avatarUsuario()` no sistema web).
class AvatarUsuario extends StatelessWidget {
  const AvatarUsuario({
    super.key,
    required this.nome,
    this.foto,
    this.tamanho = 36,
    this.corBorda,
  });

  final String nome;
  final Uint8List? foto;
  final double tamanho;

  /// Borda colorida (ex.: destaque do módulo pessoal na tela de perfil).
  final Color? corBorda;

  String get _inicial {
    final limpo = nome.trim();
    return limpo.isEmpty
        ? 'U'
        : String.fromCharCode(limpo.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final borda = corBorda == null
        ? Border.all(color: c.borda)
        : Border.all(color: corBorda!, width: tamanho > 60 ? 3 : 2);
    return Semantics(
      image: true,
      label: foto == null ? 'Sem foto de perfil' : 'Foto de $nome',
      child: Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.fundoCardAlt,
          border: borda,
          image: foto == null
              ? null
              : DecorationImage(image: MemoryImage(foto!), fit: BoxFit.cover),
        ),
        alignment: Alignment.center,
        child: foto == null
            ? ExcludeSemantics(
                child: Text(
                  _inicial,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: tamanho * 0.42,
                    color: c.link,
                    height: 1,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
