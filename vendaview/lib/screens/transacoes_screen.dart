import 'package:flutter/material.dart';

import '../models/transacao.dart';
import '../services/transacao_service.dart';
import '../utils/formatadores.dart';

class TransacoesScreen extends StatefulWidget {
  const TransacoesScreen({super.key});

  @override
  State<TransacoesScreen> createState() => _TransacoesScreenState();
}

class _TransacoesScreenState extends State<TransacoesScreen> {
  static const _tamanhoPagina = 20;

  final _servico = TransacaoService();
  final _rolagem = ScrollController();
  final List<Transacao> _itens = [];

  int _proximaPagina = 1;
  int _total = 0;
  bool _temMais = true;
  bool _carregando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _rolagem.addListener(_aoRolar);
    WidgetsBinding.instance.addPostFrameCallback((_) => _carregarMais());
  }

  @override
  void dispose() {
    _rolagem.removeListener(_aoRolar);
    _rolagem.dispose();
    super.dispose();
  }

  void _aoRolar() {
    if (!_rolagem.hasClients) return;
    final posicao = _rolagem.position;
    if (posicao.pixels >= posicao.maxScrollExtent - 300) {
      _carregarMais();
    }
  }

  Future<void> _carregarMais() async {
    // Após um erro, só tenta de novo pelo botão (evita loop a cada rolagem).
    if (_carregando || !_temMais) return;

    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      final pagina = await _servico.listarTransacoes(
        pagina: _proximaPagina,
        tamanho: _tamanhoPagina,
      );
      if (!mounted) return;
      setState(() {
        _itens.addAll(pagina.itens);
        _total = pagina.total;
        _temMais = pagina.temMais;
        _proximaPagina++;
        _carregando = false;
      });
      // Se a página não encheu a tela, não haverá rolagem para disparar
      // a próxima carga — então verifica de novo após o layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _erro == null) _aoRolar();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível carregar as transações.';
      });
    }
  }

  Future<void> _recomecar() async {
    if (_carregando) return;
    setState(() {
      _itens.clear();
      _proximaPagina = 1;
      _total = 0;
      _temMais = true;
      _erro = null;
    });
    await _carregarMais();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transações'),
        actions: [
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text('${_itens.length} de $_total')),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _recomecar,
        child: ListView.builder(
          controller: _rolagem,
          physics: const AlwaysScrollableScrollPhysics(),
          // +1 = a última linha é o rodapé (carregando / erro / fim)
          itemCount: _itens.length + 1,
          itemBuilder: (context, i) {
            if (i < _itens.length) {
              return _ItemTransacao(transacao: _itens[i]);
            }
            return _rodape();
          },
        ),
      ),
    );
  }

  Widget _rodape() {
    if (_erro != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(_erro!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _carregarMais,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }
    if (_temMais) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_itens.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: Text('Nenhuma transação encontrada.')),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text('Fim da lista · ${_itens.length} de $_total transações'),
      ),
    );
  }
}

class _ItemTransacao extends StatelessWidget {
  final Transacao transacao;

  const _ItemTransacao({required this.transacao});

  @override
  Widget build(BuildContext context) {
    final t = transacao;
    final cor = t.isReceita
        ? const Color(0xFF1B7F4B)
        : Theme.of(context).colorScheme.error;
    final d = t.data;
    final data =
        '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
    final situacao = t.isConcluida ? '' : ' · ${t.status.name}';

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: cor.withValues(alpha: 0.12),
        child: Icon(t.isReceita ? Icons.add : Icons.remove, color: cor),
      ),
      title: Text(t.descricao ?? t.categoria),
      subtitle: Text('$data · ${t.formaPagamento}$situacao'),
      trailing: Text(
        '${t.isReceita ? '+' : '−'} ${Formatadores.moeda(t.valor)}',
        style: TextStyle(
          color: cor,
          fontWeight: FontWeight.w600,
          decoration: t.status == StatusTransacao.cancelada
              ? TextDecoration.lineThrough
              : null,
        ),
      ),
    );
  }
}
