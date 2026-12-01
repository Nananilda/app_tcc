import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/alertas/alertas_screen.dart';
import 'screens/alertas/novo_alerta_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/estoques/estoque_detalhes_screen.dart';
import 'screens/estoques/estoque_form_screen.dart';
import 'screens/estoques/estoques_screen.dart';
import 'screens/perfil/perfil_screen.dart';
import 'screens/relatorios/relatorio_screen.dart';
import 'screens/sensores/graficos_sensores_screen.dart';
import 'screens/sensores/listar_sensores_screen.dart';
import 'screens/sensores/sensor_desativar_screen.dart';
import 'screens/sensores/sensor_detalhes_screen.dart';
import 'screens/sensores/sensor_form_screen.dart';
import 'screens/usuarios/gestao_usuarios_screen.dart';
import 'screens/usuarios/usuario_desativar_screen.dart';
import 'screens/usuarios/usuario_form_screen.dart';
import 'state/app_state.dart';
import 'widgets/cabecalho_pagina.dart';
import 'widgets/tela_padrao.dart';

/// Lê um parâmetro inteiro da rota (`/sensores/:id`) ou da consulta (`?estoque_id=`).
int? _inteiro(String? valor) {
  final n = int.tryParse(valor ?? '');
  return (n == null || n < 1) ? null : n;
}

/// Rotas que só administradores podem abrir (equivalem ao exigirAdmin() do web).
bool _rotaDeAdministrador(String caminho) {
  if (caminho.startsWith('/usuarios')) return true;
  if (caminho == '/alertas/novo') return true;
  if (caminho == '/estoques/novo' ||
      (caminho.startsWith('/estoques/') && caminho.endsWith('/editar'))) {
    return true;
  }
  if (caminho == '/sensores/gestao' || caminho == '/sensores/novo') return true;
  if (caminho.startsWith('/sensores/') &&
      (caminho.endsWith('/editar') || caminho.endsWith('/desativar'))) {
    return true;
  }
  return false;
}

/// Rotas do app e regras de acesso (equivalem ao exigirLogin()/exigirAdmin()
/// do sistema web). O servidor confere as permissões de novo em cada chamada.
GoRouter buildRouter(AppState appState) {
  return GoRouter(
    initialLocation: '/login',
    // Só mudanças de sessão (login/logout/perfil) reavaliam as rotas.
    refreshListenable: appState.mudancaDeSessao,
    redirect: (context, state) {
      final logado = appState.estaLogado;
      final caminho = state.uri.path;
      final indoParaLogin = caminho == '/login';

      // exigirLogin(): sem sessão, força para a tela de autenticação.
      if (!logado && !indoParaLogin) return '/login';

      // Já logado tentando acessar /login → manda para o painel.
      if (logado && indoParaLogin) return '/painel';

      // Endereços antigos do app continuam funcionando.
      if (caminho == '/sensores/listar') return '/sensores';

      // exigirAdmin(): áreas de gestão. Usuário comum volta para a consulta.
      if (logado && !appState.ehAdmin && _rotaDeAdministrador(caminho)) {
        if (caminho.startsWith('/sensores')) return '/sensores';
        if (caminho.startsWith('/estoques')) return '/estoques';
        if (caminho.startsWith('/alertas')) return '/alertas';
        return '/painel';
      }
      return null;
    },
    errorBuilder: (context, state) => const _PaginaNaoEncontrada(),
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/painel',
        builder: (context, state) => const DashboardScreen(),
      ),

      // Monitoramento
      GoRoute(
        path: '/graficos',
        builder: (context, state) => GraficosSensoresScreen(
          estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
          sensorId: _inteiro(state.uri.queryParameters['sensor_id']),
        ),
      ),
      GoRoute(
        path: '/alertas',
        builder: (context, state) => AlertasScreen(
          estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
          sensorId: _inteiro(state.uri.queryParameters['sensor_id']),
        ),
        routes: [
          GoRoute(
            path: 'novo',
            builder: (context, state) => const NovoAlertaScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/relatorios',
        builder: (context, state) => RelatorioScreen(
          estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
          sensorId: _inteiro(state.uri.queryParameters['sensor_id']),
        ),
      ),

      // Sensores: consulta, gestão, cadastro, detalhes, edição e desativação.
      GoRoute(
        path: '/sensores',
        builder: (context, state) => ListarSensoresScreen(
          estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
        ),
        routes: [
          GoRoute(
            path: 'gestao',
            builder: (context, state) => ListarSensoresScreen(
              gestao: true,
              estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
            ),
          ),
          // "novo" vem ANTES de ":id", senão seria lido como um id.
          GoRoute(
            path: 'novo',
            builder: (context, state) => SensorFormScreen(
              estoqueId: _inteiro(state.uri.queryParameters['estoque_id']),
            ),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = _inteiro(state.pathParameters['id']);
              return id == null
                  ? const _PaginaNaoEncontrada()
                  : SensorDetalhesScreen(id: id);
            },
            routes: [
              GoRoute(
                path: 'editar',
                builder: (context, state) {
                  final id = _inteiro(state.pathParameters['id']);
                  return id == null
                      ? const _PaginaNaoEncontrada()
                      : SensorFormScreen(id: id);
                },
              ),
              GoRoute(
                path: 'desativar',
                builder: (context, state) {
                  final id = _inteiro(state.pathParameters['id']);
                  return id == null
                      ? const _PaginaNaoEncontrada()
                      : SensorDesativarScreen(id: id);
                },
              ),
            ],
          ),
        ],
      ),

      // Estoques
      GoRoute(
        path: '/estoques',
        builder: (context, state) => const EstoquesScreen(),
        routes: [
          GoRoute(
            path: 'novo',
            builder: (context, state) => const EstoqueFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = _inteiro(state.pathParameters['id']);
              return id == null
                  ? const _PaginaNaoEncontrada()
                  : EstoqueDetalhesScreen(id: id);
            },
            routes: [
              GoRoute(
                path: 'editar',
                builder: (context, state) {
                  final id = _inteiro(state.pathParameters['id']);
                  return id == null
                      ? const _PaginaNaoEncontrada()
                      : EstoqueFormScreen(id: id);
                },
              ),
            ],
          ),
        ],
      ),

      // Usuários (somente administrador, via redirect)
      GoRoute(
        path: '/usuarios',
        builder: (context, state) => const GestaoUsuariosScreen(),
        routes: [
          GoRoute(
            path: 'cadastro',
            builder: (context, state) => const UsuarioFormScreen(),
          ),
          GoRoute(
            path: ':id/editar',
            builder: (context, state) {
              final id = _inteiro(state.pathParameters['id']);
              return id == null
                  ? const _PaginaNaoEncontrada()
                  : UsuarioFormScreen(id: id);
            },
          ),
          GoRoute(
            path: ':id/desativar',
            builder: (context, state) => UsuarioDesativarScreen(
              id: _inteiro(state.pathParameters['id']),
            ),
          ),
        ],
      ),

      // Configurações pessoais
      GoRoute(
        path: '/perfil',
        builder: (context, state) => const PerfilScreen(),
      ),
    ],
  );
}

/// Exibida quando o endereço não corresponde a nenhuma tela.
class _PaginaNaoEncontrada extends StatelessWidget {
  const _PaginaNaoEncontrada();

  @override
  Widget build(BuildContext context) {
    return const TelaPadrao(
      tituloPagina: 'Página não encontrada',
      larguraMaxima: 700,
      children: [
        CabecalhoPagina(
          titulo: 'Página não encontrada',
          subtitulo: 'O endereço acessado não existe neste aplicativo.',
          acoes: [BotaoVoltar(padrao: '/painel', rotulo: 'Voltar ao painel')],
        ),
      ],
    );
  }
}
