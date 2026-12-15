import 'package:flutter/material.dart';

import '../models/resumo_financeiro.dart';
import '../services/auth_service.dart';
import '../services/transacao_service.dart';
import '../utils/formatadores.dart';
import '../widgets/card_indicador.dart';
import '../widgets/card_meta.dart';
import '../widgets/card_saldo.dart';
import '../widgets/graficos_despesas.dart';
import '../widgets/grafico_fluxo_caixa.dart';
import '../widgets/lista_formas_pagamento.dart';
import '../widgets/secao_grafico.dart';
import 'login_screen.dart';
import 'transacoes_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = AuthService();
  final _servico = TransacaoService();
  late Future<ResumoFinanceiro> _futuroResumo;

  @override
  void initState() {
    super.initState();
    _futuroResumo = _servico.carregarResumo();
    // Entrou ou saiu: os dados mudam (completo x público), então busca de novo.
    _auth.addListener(_recarregar);
  }

  @override
  void dispose() {
    // AuthService é um singleton e vive mais que a tela.
    _auth.removeListener(_recarregar);
    super.dispose();
  }

  /// Busca os dados de novo no servidor.
  void _recarregar() {
    if (!mounted) return;
    final novaBusca = _servico.carregarResumo();
    setState(() {
      _futuroResumo = novaBusca;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VendaView'),
        actions: [
          _auth.logado
              ? IconButton(
                  tooltip: 'Sair',
                  icon: const Icon(Icons.logout),
                  onPressed: _sair,
                )
              : TextButton.icon(
                  onPressed: () => _abrirLogin(context),
                  icon: const Icon(Icons.login),
                  label: const Text('Entrar'),
                ),
        ],
      ),
      body: FutureBuilder<ResumoFinanceiro>(
        future: _futuroResumo,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Não foi possível carregar os dados.\n'
                      'Verifique sua conexão e tente novamente.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _recarregar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            );
          }
          final resumo = snapshot.data!;

          final usuario = resumo.publico ? null : _auth.usuario;
          return _Dashboard(resumo: resumo, usuario: usuario);
        },
      ),
    );
  }

  void _sair() {
    final mensageiro = ScaffoldMessenger.of(context);

    _auth.sair();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );

    mensageiro.showSnackBar(
      const SnackBar(content: Text('Você saiu. Agora está no modo visitante.')),
    );
  }
}

void _abrirLogin(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}

class _Dashboard extends StatelessWidget {
  final ResumoFinanceiro resumo;
  final Usuario? usuario; // null = visitante
  const _Dashboard({required this.resumo, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final logado = usuario != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: logado ? _painelCompleto(context) : _painelVisitante(),
    );
  }

  /// Visitante: só o gráfico menos sensível, sem valores em R$.
  List<Widget> _painelVisitante() {
    return [
      const _AvisoVisitante(),
      const SizedBox(height: 16),
      _secaoFormasPagamento(mostrarValores: false),
      const SizedBox(height: 16),
      const _CardBloqueado(),
    ];
  }

  /// Logado: tudo, com valores.
  List<Widget> _painelCompleto(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final meses = resumo.porMes.keys;
    final periodo = meses.isEmpty
        ? 'o período'
        : Formatadores.periodo(meses.first, meses.last);

    return [
      Text(
        'Olá, ${usuario!.nome} · ${usuario!.loja}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      CardSaldo(saldo: resumo.saldo, margem: resumo.margem, periodo: periodo),
      const SizedBox(height: 16),
      // Só do usuário logado: meta mensal e contadores de atividade.
      CardMeta(porMes: resumo.porMes),
      const SizedBox(height: 16),
      CardIndicador(
        icone: Icons.arrow_upward,
        titulo: 'Despesas',
        valor: Formatadores.moeda(resumo.totalDespesas),
        detalhe: 'Fixas e variáveis',
        cor: cores.error,
      ),
      const SizedBox(height: 12),
      CardIndicador(
        icone: Icons.remove_shopping_cart,
        titulo: 'Vendas Perdidas',
        valor: Formatadores.moeda(resumo.vendasPerdidas),
        detalhe: 'Vendas canceladas',
        cor: const Color(0xFF3B5BA9),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const TransacoesScreen())),
        icon: const Icon(Icons.list_alt),
        label: const Text('Transações: conferir e anotar'),
      ),
      const SizedBox(height: 24),
      SecaoGrafico(
        titulo: 'Fluxo de caixa',
        subtitulo:
            'Receitas e despesas concluídas, mês a mês. '
            'Toque numa barra para ver o valor.',
        child: GraficoFluxoCaixa(porMes: resumo.porMes),
      ),
      const SizedBox(height: 16),
      SecaoGrafico(
        titulo: 'Para onde vai o dinheiro',
        subtitulo: 'Despesas por categoria. Toque numa fatia ou na legenda.',
        child: GraficoDespesas(porCategoria: resumo.despesasPorCategoria),
      ),
      const SizedBox(height: 16),
      _secaoFormasPagamento(mostrarValores: true),
    ];
  }

  Widget _secaoFormasPagamento({required bool mostrarValores}) {
    return SecaoGrafico(
      titulo: 'Como os clientes pagam',
      subtitulo: mostrarValores
          ? 'Receitas concluídas por forma de pagamento.'
          : 'Participação de cada forma de pagamento nas vendas.',
      child: ListaFormasPagamento(
        porForma: resumo.receitasPorFormaPagamento,
        mostrarValores: mostrarValores,
      ),
    );
  }
}

class _AvisoVisitante extends StatelessWidget {
  const _AvisoVisitante();

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cores.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, color: cores.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Você está no modo visitante e vê apenas um resumo. '
              'Entre para ver os valores e todos os relatórios da loja.',
              style: TextStyle(color: cores.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mostra ao visitante o que existe, mas só aparece depois do login.
class _CardBloqueado extends StatelessWidget {
  const _CardBloqueado();

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;

    Widget item(String nome) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 18, color: cores.onSurfaceVariant),
          const SizedBox(width: 8),
          Text(nome),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Disponível após o login',
            style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          item('Saldo e margem de lucro'),
          item('Despesas e vendas perdidas'),
          item('Fluxo de caixa mês a mês'),
          item('Despesas por categoria'),
          item('Valores em R\$ por forma de pagamento'),
          item('Lista de todas as transações'),
          item('Conferir transações e escrever anotações'),
          item('Meta de faturamento mensal'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _abrirLogin(context),
            icon: const Icon(Icons.login),
            label: const Text('Entrar para ver'),
          ),
        ],
      ),
    );
  }
}
