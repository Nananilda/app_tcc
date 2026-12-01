<p align="center">
  <img src="docs/identidade/akron-logo-completa.png" alt="ÁKRON" width="180">
</p>

<h1 align="center">ÁKRON — aplicativo</h1>

<p align="center"><em>Monitoramento Ambiental de Estoques · Flutter</em></p>

Aplicativo em **Flutter** (Android, iOS, web e desktop) do sistema ÁKRON: painel, monitoramento
dos sensores, alertas, relatórios, estoques, sensores, usuários e configurações pessoais — com
**tema claro e escuro**. Ele usa a mesma base de dados do **sistema web** (pasta `public_html/akron`,
publicado em `https://athenas.dev.br/akron/`) por meio da API JSON da pasta `akron/api`, e segue as
mesmas telas, regras e textos da versão 4.0 do web.

![Painel do aplicativo nos temas claro e escuro](docs/capturas/desktop/04-painel.png)

---

## Sumário

1. [Telas](#telas)
2. [Como rodar](#como-rodar)
3. [Como o app se conecta ao banco de dados](#como-o-app-se-conecta-ao-banco-de-dados)
4. [Contas de teste](#contas-de-teste)
5. [Tema claro e escuro](#tema-claro-e-escuro)
6. [Identidade visual](#identidade-visual)
7. [Estrutura do código](#estrutura-do-código)
8. [Padrão de nomes](#padrão-de-nomes)
9. [Testes](#testes)
10. [Notas por plataforma](#notas-por-plataforma)
11. [Limitações conhecidas e próximos passos](#limitações-conhecidas-e-próximos-passos)

---

## Telas

Cada imagem mostra o **tema claro** (esquerda) e o **tema escuro** (direita), com os dados de
demonstração do sistema web. As versões de celular estão em
[`docs/capturas/celular`](docs/capturas/celular) (mesmos nomes de arquivo).

| Tela | Captura |
|------|---------|
| Login (com o status do servidor e o botão **Servidor**) | ![Login](docs/capturas/desktop/01-login.png) |
| Endereço do servidor: sistema publicado, XAMPP ou emulador | ![Servidor](docs/capturas/desktop/02-login-servidor.png) |
| Login recusado | ![Erro de login](docs/capturas/desktop/03-login-erro.png) |
| Painel: indicadores e módulos de **Monitoramento**, **Gestão** e **Pessoal** | ![Painel](docs/capturas/desktop/04-painel.png) |
| Monitoramento: leituras atuais e um gráfico por tipo de medição (atualiza a cada 15 s) | ![Monitoramento](docs/capturas/desktop/05-monitoramento.png) |
| Alertas: filtros, contagem por gravidade, reconhecer/resolver e exportar CSV/PDF | ![Alertas](docs/capturas/desktop/06-alertas.png) |
| Novo alerta: manual ou registrando uma leitura (administrador) | ![Novo alerta](docs/capturas/desktop/07-novo-alerta.png) |
| Relatórios: resumo estatístico, gráficos, histórico e exportação CSV/PDF | ![Relatórios](docs/capturas/desktop/08-relatorios.png) |
| Consulta de sensores (última leitura e comunicação) | ![Consulta](docs/capturas/desktop/09-sensores-consulta.png) |
| Gestão de sensores (administrador) | ![Gestão de sensores](docs/capturas/desktop/10-sensores-gestao.png) |
| Detalhes do sensor: identificação, comunicação, limites e histórico | ![Sensor](docs/capturas/desktop/11-sensor-detalhes.png) |
| Cadastro/edição de sensor com limites ambientais | ![Cadastro de sensor](docs/capturas/desktop/12-sensor-cadastro.png) |
| Gestão de estoques: condição ambiental, comunicação e situação | ![Estoques](docs/capturas/desktop/13-estoques.png) |
| Detalhes do estoque | ![Estoque](docs/capturas/desktop/14-estoque-detalhes.png) |
| Gestão de usuários | ![Usuários](docs/capturas/desktop/15-usuarios.png) |
| Cadastro de usuário com estoques autorizados | ![Cadastro de usuário](docs/capturas/desktop/16-usuario-cadastro.png) |
| Desativar usuário (confirmação; a exclusão definitiva fica só no web) | ![Desativar](docs/capturas/desktop/17-usuario-desativar.png) |
| Configurações pessoais: nome, foto, tema e senha | ![Configurações](docs/capturas/desktop/18-configuracoes.png) |
| Painel de um usuário comum (sem os módulos de gestão) | ![Usuário comum](docs/capturas/desktop/19-painel-usuario.png) |

---

## Como rodar

### Requisitos

- **Flutter com Dart 3.12 ou mais novo** — testado com Flutter 3.47.7
- O **sistema web** rodando: o publicado na hospedagem ou uma cópia local no XAMPP
  (veja `akron/COMO-RODAR-LOCAL.md` no projeto web)

### Passo a passo

```bash
flutter pub get
flutter run                      # escolha o aparelho/emulador, ou: flutter run -d chrome
```

Por padrão o app usa o **sistema publicado** (`https://athenas.dev.br/akron/api`). Para usar outro
servidor, toque em **Servidor** na tela de login e escolha um atalho ou digite o endereço da pasta
`akron/api`:

| Onde o app roda | Endereço da API |
|-----------------|-----------------|
| Qualquer aparelho, usando o sistema publicado | `https://athenas.dev.br/akron/api` (atalho **Sistema publicado**) |
| Navegador ou desktop no mesmo PC do XAMPP | `http://localhost/public_html/akron/api` (atalho **XAMPP neste computador**) |
| Emulador Android → XAMPP do PC | `http://10.0.2.2/public_html/akron/api` (atalho **Emulador Android**) |
| Celular físico na mesma rede Wi-Fi | `http://192.168.0.10/public_html/akron/api` (troque pelo IP do PC do XAMPP) |
| PHP embutido (`php -S 0.0.0.0:8000 router-dev.php` dentro da pasta `akron`) | `http://IP-DO-PC:8000/api` |

O botão **Testar** confirma que o servidor *e o banco de dados* respondem, e **Salvar** guarda o
endereço no aparelho. Abaixo do login aparece sempre a qual servidor o app está conectado.

Também é possível definir o endereço **na compilação**, sem mexer em código:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.0.10/public_html/akron/api
flutter build web --release --dart-define=API_BASE_URL=http://192.168.0.10/public_html/akron/api
```

Ordem de prioridade: endereço salvo em "Servidor" → `--dart-define` → sistema publicado.

> **Android e iOS:** o XAMPP usa `http://` (sem HTTPS). Por isso o app já vem liberado para HTTP
> (`usesCleartextTraffic` / `NSAppTransportSecurity`). O sistema publicado usa HTTPS; se o app for
> usar só ele, **remova essas liberações** (veja [Notas por plataforma](#notas-por-plataforma)).

---

## Como o app se conecta ao banco de dados

```
 App Flutter ──HTTP/JSON──▶ API PHP (akron/api) ──PDO──▶ MySQL/MariaDB (o mesmo banco do site)
```

O aplicativo **nunca fala direto com o MySQL**: quem consulta o banco é o PHP, e o app usa a API
(`lib/services/api_service.dart`). Assim a senha do banco não fica dentro do aplicativo, as regras
(validação, permissões, estoques autorizados) valem igualmente para o site e para o app, e o MySQL
não precisa ficar exposto na internet.

| Arquivo da API | Uso no app |
|----------------|------------|
| `status.php` | botão **Testar** e indicador de conexão no login |
| `login.php` / `logout.php` | entrar e sair (o login devolve um `token`, enviado depois como `Authorization: Bearer …`) |
| `dashboard.php` | indicadores do painel, leituras atuais e alertas recentes |
| `leituras.php` | séries do monitoramento (GET) e registro de leitura de teste (POST) |
| `alertas.php` | lista paginada, contagem, criar, reconhecer, resolver e exportar CSV/PDF |
| `relatorio.php` | resumo, histórico, alertas do período e exportação CSV/PDF |
| `sensores.php` / `estoques.php` / `usuarios.php` | consulta, cadastro, edição e desativação |
| `conta.php` | Configurações pessoais (nome, foto, tema e senha) |

- **Sessão:** se o servidor responder 401 (sessão vencida, conta desativada etc.), o app volta ao
  login com um aviso.
- **Permissões:** usuários comuns veem só os estoques autorizados e não têm os módulos de gestão;
  o servidor confere isso de novo em toda chamada.
- **Exclusão definitiva** de sensores e usuários continua só no sistema web (como no web, o app
  desativa e preserva o histórico).
- **Versão do servidor:** a exportação de alertas (`alertas.php?formato=csv|pdf`) e a escolha de
  registros por página foram acrescentadas à API junto com esta versão do app. O servidor precisa
  ter o `akron/api/alertas.php` atualizado; com o antigo, o app mostra "Não foi possível gerar o
  arquivo." e o restante funciona normalmente.
- **Erros amigáveis:** servidor fora do ar, endereço errado, resposta inesperada e tempo esgotado
  (12 s) viram mensagens em português, sem travar o app.

---

## Contas de teste

No sistema local (XAMPP), depois de importar `akron/sql/schema.sql`:

| Login | Senha | Perfil |
|-------|-------|--------|
| `admin` | `Admin@123` | Administrador principal |

Com os dados de demonstração (`php sql\demonstracao.php instalar`, na pasta `akron`), que criam
estoques, sensores, leituras e alertas de exemplo:

| Login | Senha | Perfil |
|-------|-------|--------|
| `marina.costa` | `Demo@2026` | Administrador |
| `ana.souza` | `Demo@2026` | Usuário (estoques autorizados) |
| `carlos.lima` | `Demo@2026` | Usuário (estoques autorizados) |

No sistema publicado valem as contas cadastradas lá.

---

## Tema claro e escuro

- O tema é escolhido em **Configurações pessoais** (Automático, Claro ou Escuro), como no web. A
  escolha fica **salva na conta** (vale no site e em outros aparelhos) e também no aparelho, para a
  tela de login já abrir no tema certo. "Automático" acompanha o modo do aparelho.
- Todas as cores vêm de **uma única fonte**, `lib/theme/cores.dart` (`AkronCores`, uma
  `ThemeExtension`). Os nomes espelham as variáveis CSS do site (`fundoCard` ↔ `--cor-fundo-card`),
  e cada módulo tem a sua cor de destaque, como no web (`lib/navegacao/modulos.dart`).
- `lib/theme/tema.dart` traduz esses tokens para o Material 3: `AkronTema.claro` e `AkronTema.escuro`.
- Nas telas, nunca se escreve cor fixa: `final c = context.cores;` → `c.fundoCard`, `c.textoSuave`…
- Os gráficos (`fl_chart`) usam as cores `grafico*` do tema e mostram as faixas de atenção e crítico.
- Contraste conferido por teste automático (WCAG AA — texto ≥ 4,5:1; logo ≥ 3:1), nos dois temas.

---

## Identidade visual

- **Logo e nome ÁKRON** em `assets/images/` (símbolo, nome e versão completa). As imagens são
  *máscaras brancas* com transparência: o widget `AkronLogo` as pinta com a cor da marca do tema atual.
- **Ícone do app** (Android, iOS, macOS, Windows e web) e **nome "ÁKRON"** configurados em cada plataforma.
- **Tipografia:** Montserrat (títulos) e Inter (texto), embutidas em `assets/fonts/`
  (funcionam sem internet; licença OFL ao lado dos arquivos).
- Na web há uma **tela de abertura** com a logo, no tema do aparelho, até o app carregar.
- Arte original em alta resolução: `docs/identidade/`.

---

## Estrutura do código

```
lib/
├── main.dart                 Ponto de entrada (AkronApp): estado, tema, rotas e idioma pt-BR
├── router.dart               Rotas (go_router) e regras de acesso: login obrigatório, áreas de admin
├── config/api_config.dart    Endereço da API (botão "Servidor", --dart-define ou sistema publicado)
├── services/api_service.dart Cliente HTTP da API (token Bearer, tempo limite, downloads, erros amigáveis)
├── state/
│   ├── app_state.dart        Sessão + dados (provider): painel, alertas, sensores, estoques, usuários, conta
│   └── tema_controller.dart  Tema (automático/claro/escuro) aplicado e salvo no aparelho
├── models/                   Sensor, Alerta, Leitura, Estoque, Usuario, ResumoPainel e filtros
├── navegacao/                Módulos do painel (grupos, rotas, ícones e cores) e navegação com retorno
├── theme/                    cores.dart (AkronCores) e tema.dart (AkronTema.claro / .escuro)
├── screens/                  Uma pasta por assunto: auth, dashboard, sensores, alertas, relatorios,
│                             estoques, usuarios e perfil
└── widgets/                  Peças reutilizáveis: TelaPadrao, Topbar (com a trilha), CabecalhoPagina,
                              Grade, GraficoSerie, CartaoAlerta, TabelaDados (vira cartões no celular),
                              StatusBadge, FeedbackBox, CampoSelecao, CampoSenha, botões…
```

As telas só pedem coisas ao `AppState` (`context.read<AppState>().carregarAlertas(...)`); elas
nunca montam requisições. Toda tela autenticada usa `TelaPadrao` (barra superior com a trilha
"Painel / Grupo / Página" + área rolável centralizada) e todo formulário usa os mesmos campos,
botões e caixas de mensagem, que rolam a tela até elas para aparecerem também no celular.
Formulários abertos a partir de uma lista devolvem a mensagem de sucesso para a lista
(`abrir`/`voltar` em `lib/navegacao/navegacao.dart`).

---

## Padrão de nomes

- **Arquivos:** `snake_case.dart`; **classes:** `PascalCase`; **membros:** `camelCase`.
- **Domínio em português**, igual ao sistema web: `Sensor`, `Alerta`, `Estoque`, `Usuario`,
  `carregarAlertas()`, `cadastrarUsuario()`.
- Telas terminam em `Screen` (`ListarSensoresScreen`, `SensorFormScreen`); o que é do app inteiro
  leva o prefixo `Akron` (`AkronApp`, `AkronCores`, `AkronTema`, `AkronLogo`, `ModuloAkron`).

---

## Testes

```bash
flutter analyze      # análise estática: sem avisos
flutter test         # 98 testes (+4 de integração, desligados por padrão)
```

| Arquivo | O que cobre |
|---------|-------------|
| `modelos_test.dart` | leitura do JSON da API (números como texto, valores ausentes, tipos removidos), limites e formatação |
| `cores_test.dart` | contraste WCAG AA dos dois temas e consistência dos tokens |
| `api_config_test.dart` | endereço do servidor: padrão, atalhos, normalização e validação |
| `app_state_test.dart` | login, token Bearer, sessão expirada (401), permissões, filtros, cadastros, alertas e conta |
| `telas_test.dart` | o app inteiro rodando: login, servidor, painel por perfil, usuários e configurações pessoais |
| `telas_dados_test.dart` | monitoramento, alertas (atendimento e exportação), novo alerta, relatórios, sensores e estoques — no computador e no celular, claro e escuro |
| `integracao_api_real_test.dart` | o `AppState` contra a API PHP **de verdade** (opcional, veja abaixo) |

Os testes usam um **servidor falso** (`test/apoio/servidor_falso.dart`) que imita a API PHP, então
rodam sem rede nem banco. O teste de integração fala com um servidor real e **cadastra registros**,
então use só um banco local de testes (nunca o publicado):

```bash
flutter test test/integracao_api_real_test.dart --dart-define=AKRON_API_REAL=http://localhost/public_html/akron/api --dart-define=AKRON_ADMIN_SENHA=Admin@123
```

---

## Notas por plataforma

O app foi **executado e capturado no Flutter Web** (Chromium) contra o sistema PHP/MySQL de verdade,
nos dois temas e em tela de computador e de celular; os testes automáticos cobrem a lógica e as telas.
As demais plataformas têm nome, ícone e permissões configurados, **mas não foram compiladas neste
ambiente** — confira o primeiro `flutter run` em cada uma.

| Plataforma | O que foi ajustado |
|------------|--------------------|
| **Android** | nome "ÁKRON", ícones, permissão `INTERNET` e `usesCleartextTraffic` (HTTP do XAMPP) |
| **iOS** | nome "ÁKRON", ícones, `NSAppTransportSecurity` (HTTP do XAMPP) e `NSPhotoLibraryUsageDescription` (foto do perfil) |
| **macOS** | nome, ícones, `com.apple.security.network.client` (rede) e `files.user-selected.read-only` (foto do perfil) |
| **Windows / Linux** | título da janela "ÁKRON", ícone e informações do executável |
| **Web** | título, descrição, `lang="pt-BR"`, cor do navegador por tema, tela de abertura e `manifest.json` (instalável) |

Exportações (CSV/PDF): no celular, no macOS e no Windows abre o compartilhamento do sistema
(salvar, e-mail, WhatsApp…); no navegador, o arquivo é baixado. No Linux o pacote `share_plus` não
compartilha arquivos, então a exportação mostra um aviso — nesse caso, exporte pelo navegador ou pelo site.

Os identificadores dos pacotes continuam `com.example.*` (padrão do `flutter create`). **Troque-os
antes de publicar nas lojas** (Android: `applicationId` em `android/app/build.gradle`; iOS/macOS:
Bundle Identifier no Xcode).

---

## Limitações conhecidas e próximos passos

- A sessão dura 2 h; não há "manter conectado" nem renovação automática do token.
- O token fica só em memória: fechar o app exige novo login (escolha deliberada — nada sensível é gravado no aparelho).
- O monitoramento atualiza por consulta periódica (a cada 15 s), não por *push*; alertas não geram notificação no celular.
- Exclusão definitiva de sensores e usuários só no sistema web.
- Alertas resolvidos são excluídos automaticamente pelo servidor 30 dias após a resolução (regra do web).
- Em produção: só HTTPS e restrição de CORS no servidor; remover as liberações de HTTP em Android/iOS.

---

## Créditos e licenças

- Fontes [Inter](https://rsms.me/inter/) e [Montserrat](https://github.com/JulietaUla/Montserrat) — SIL Open Font License 1.1
  (`assets/fonts/LICENCA-*-OFL.txt`).
- Logo e nome **ÁKRON**: identidade visual do projeto.
