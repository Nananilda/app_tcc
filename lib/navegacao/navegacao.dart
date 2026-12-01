import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

/// Navegação no estilo do sistema web (parâmetro `voltar`): cada tela que
/// abre outra guarda a origem, e "Voltar"/"Cancelar"/"Salvar" retornam a ela.
///
/// [abrir] empilha a tela e devolve a mensagem de sucesso que ela informar ao
/// voltar (padrão Post/Redirect/Get do web: a tela de origem mostra o aviso).
Future<String?> abrir(BuildContext context, String rota) {
  return context.push<String>(rota);
}

/// Volta para a tela de origem; sem origem (acesso direto ao endereço), vai
/// para [padrao]. [mensagem] aparece na tela de destino como aviso de sucesso.
void voltar(BuildContext context, {required String padrao, String? mensagem}) {
  if (context.canPop()) {
    context.pop(mensagem);
    return;
  }
  if (mensagem != null && mensagem.isNotEmpty) {
    context.read<AppState>().definirMensagem(mensagem);
  }
  context.go(padrao);
}
