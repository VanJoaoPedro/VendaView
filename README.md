# VendaView

Aplicativo móvel de **relatório financeiro para lojistas**, feito em Flutter, com back-end em Python (FastAPI) e MySQL rodando em containers Docker.

O app mostra saldo, margem, despesas, vendas perdidas, fluxo de caixa mês a mês, despesas por categoria e formas de pagamento. Os dados vêm de vendas reais do dataset público da Olist (e-commerce brasileiro), tratados em Python.

Trabalho da disciplina **Programação Móvel** – IFBA. Aluno: João Pedro Silva Prado.

## Funcionalidades

### Visitante (sem login)
- Vê apenas a participação de cada forma de pagamento nas vendas, em percentuais e sem valores em R$.
- Vê a lista do que fica disponível depois do login e pode criar uma conta.

### Usuário logado
- Painel completo: saldo, margem, despesas, vendas perdidas, fluxo de caixa e gráficos.
- Lista de todas as transações com **lazy-loading** (20 por vez, carregando ao rolar).
- **Conferir transações**: marcar e desmarcar uma transação como conferida.
- **Anotações**: escrever e apagar comentários numa transação, com o nome de quem escreveu e a data.
- **Meta de faturamento mensal**: definir, alterar e remover a meta, e ver o progresso no painel.
- Contadores da própria atividade (quantas transações conferiu e quantas anotações escreveu).

Conferidas, anotações e meta ficam salvas **no nome de quem está logado**. Cada usuário vê apenas as suas.

## Arquitetura

```
 App Flutter (vendaview/)
   │  HTTP + JSON (token JWT no cabeçalho Authorization)
   ├──► servico_auth        :8001  cadastro e login, gera o token JWT
   ├──► servico_transacoes  :8002  resumo do painel e lista paginada de transações
   └──► servico_interacoes  :8003  conferidas, anotações e meta do usuário logado
                 │
                 └──► banco (MySQL 8.4)  :3307 no PC  (3306 dentro do Docker)
```

Cada serviço roda no seu próprio container, e o banco de dados também. Os três serviços usam o mesmo segredo JWT: o serviço de autenticação gera o token no login, e os outros dois conferem o token sozinhos para saber quem é o usuário.

| Container | Pasta | Porta no PC |
|---|---|---|
| `vendaview-banco` | `backend/banco/` | 3307 |
| `vendaview-auth` | `backend/servico_auth/` | 8001 |
| `vendaview-transacoes` | `backend/servico_transacoes/` | 8002 |
| `vendaview-interacoes` | `backend/servico_interacoes/` | 8003 |

### Banco de dados

O banco é criado sozinho na primeira vez que o container do MySQL sobe, pelos scripts em `backend/banco/init/`:

| Script | O que faz |
|---|---|
| `01_estrutura.sql` | Cria as tabelas `usuarios` e `transacoes` |
| `02_dados.sql` | Carrega as 502 transações (gerado por `backend/gerar_seed.py` a partir de `Extracao_e_tratamento_dados_py/transacoes.json`) |
| `03_interacoes.sql` | Cria as tabelas do usuário: `anotacoes`, `conferidas` e `metas` |

Não é preciso instalar o MySQL no computador: ele roda dentro do Docker.

## Requisitos

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (ou Docker Engine com Docker Compose)
- [Flutter SDK](https://docs.flutter.dev/get-started/install) com Dart 3.13 ou mais recente (versão exigida no `vendaview/pubspec.yaml`)
- Para rodar no Android: Android Studio com um emulador, ou um celular com depuração USB

## Como executar

### 1. Subir o back-end

Com o Docker aberto:

```bash
cd backend
docker compose up -d --build
```

Na primeira vez, o MySQL leva cerca de 30 segundos para criar as tabelas e carregar os dados. Os serviços só iniciam depois que o banco estiver pronto.

Para conferir:

```bash
docker compose ps        # os 4 containers devem aparecer em execução
```

Abra no navegador:
- http://localhost:8001/saude, http://localhost:8002/saude e http://localhost:8003/saude devem responder `{"status":"ok"}`
- http://localhost:8001/docs, http://localhost:8002/docs e http://localhost:8003/docs mostram a documentação de cada serviço

> **Já rodou uma versão anterior do projeto?** Os scripts do banco só rodam quando o banco é criado. Para criar as tabelas novas, apague o banco antigo e suba de novo:
> ```bash
> docker compose down -v
> docker compose up -d --build
> ```

### 2. Rodar o app

```bash
cd vendaview
flutter pub get
```

Escolha onde rodar:

| Onde | Comando |
|---|---|
| Navegador (Chrome) | `flutter run -d chrome` |
| Emulador Android | `flutter run --dart-define=API_HOST=10.0.2.2` |
| Celular na mesma rede Wi-Fi | `flutter run --dart-define=API_HOST=<IP do PC>` |

- No emulador Android, `10.0.2.2` é o endereço que aponta para o computador.
- Para descobrir o IP do PC no Windows, rode `ipconfig` e use o "Endereço IPv4" (ex.: `192.168.0.35`). Se o celular não conectar, libere as portas 8001, 8002 e 8003 no firewall.

### 3. Usar

O banco começa **sem usuários**. Abra o app, toque em **Entrar → Criar conta**, cadastre-se e faça login.

## Comandos úteis

```bash
docker compose logs -f                 # ver os logs dos serviços
docker compose logs -f interacoes      # logs de um serviço só
docker compose stop transacoes         # desligar um serviço (o app mostra erro e o botão "Tentar novamente")
docker compose start transacoes        # religar
docker compose down                    # parar tudo (os dados ficam salvos)
docker compose down -v                 # parar e APAGAR o banco
cd vendaview && flutter test           # testes do app
```

## Rotas dos serviços

**servico_auth (:8001)**

| Método | Rota | Login? | Descrição |
|---|---|---|---|
| POST | `/cadastro` | não | Cria a conta (nome, loja, e-mail, senha) |
| POST | `/login` | não | Devolve o token JWT e os dados do usuário |

**servico_transacoes (:8002)**

| Método | Rota | Login? | Descrição |
|---|---|---|---|
| GET | `/resumo/publico` | não | Percentual por forma de pagamento (modo visitante) |
| GET | `/resumo` | sim | Todos os números e gráficos do painel |
| GET | `/transacoes?pagina=1&tamanho=20` | sim | Lista paginada (lazy-loading) |

**servico_interacoes (:8003)** – todas as rotas exigem login

| Método | Rota | Descrição |
|---|---|---|
| GET | `/marcacoes?ids=...` | Conferida e número de anotações de cada transação de uma página |
| PUT / DELETE | `/transacoes/{id}/conferida` | Marca / desmarca como conferida |
| GET / POST | `/transacoes/{id}/anotacoes` | Lista / cria anotações do usuário |
| DELETE | `/anotacoes/{id}` | Apaga uma anotação (só a própria) |
| GET | `/meu-resumo` | Meta e contadores do usuário |
| PUT / DELETE | `/meta` | Define / remove a meta mensal |

## Estrutura do repositório

```
backend/
  docker-compose.yml          sobe banco + 3 serviços
  banco/init/                 scripts SQL executados na criação do banco
  servico_auth/               cadastro e login
  servico_transacoes/         painel e lista de transações
  servico_interacoes/         conferidas, anotações e meta
  gerar_seed.py               converte o JSON antigo em SQL
vendaview/                    app Flutter
  lib/services/               chamadas HTTP aos serviços (api.dart tem os endereços)
  lib/screens/                telas
  lib/widgets/                cards e gráficos
Extracao_e_tratamento_dados_py/  tratamento dos dados da Olist (Jupyter)
```

🎥 **Vídeo de apresentação:** https://youtu.be/9-Mi38vw2WY