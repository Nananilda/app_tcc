import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Entrega um arquivo exportado (CSV ou PDF) ao usuário: no celular abre a
/// folha de compartilhamento (salvar, enviar por e-mail/WhatsApp...); no
/// navegador e no computador, baixa o arquivo. Devolve a mensagem de erro, ou
/// nulo se deu certo.
Future<String?> compartilharArquivo(
  Uint8List bytes, {
  required String nome,
  required String formato,
}) async {
  final arquivo = '$nome.$formato';
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: formato == 'pdf' ? 'application/pdf' : 'text/csv',
            name: arquivo,
          ),
        ],
        fileNameOverrides: [arquivo],
      ),
    );
    return null;
  } catch (_) {
    return 'Não foi possível compartilhar o arquivo.';
  }
}
