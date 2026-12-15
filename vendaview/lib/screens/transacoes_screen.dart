import 'package:flutter/material.dart';

import '../models/interacao.dart';
import '../models/transacao.dart';
import '../services/interacao_service.dart';
import '../services/transacao_service.dart';
import '../utils/formatadores.dart';
import 'detalhe_transacao_screen.dart';

class TransacoesScreen extends StatefulWidget {
  const TransacoesScreen({super.key});

  @override
  State<TransacoesScreen> createState() => _TransacoesScreenState();
}

class _TransacoesScreenState extends State<TransacoesScreen> {
  static const _tamanhoPagina = 20;

  final _servico = TransacaoService();
  final _interacoes = InteracaoService();
  final _rolagem = ScrollController();
  final List<Transacao> _itens = [];

  /// O que o usuário logado marcou em cada transação (id -> marcação).
  final Map<String, Marcacao> _marcacoes = {};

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
      // Busca as marcações do usuário só para os itens desta página.
      _carregarMarcacoes([for (final t in pagina.itens) t.id]);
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

  /// Conferidas e anotações vêm do serviço de interações. Se ele falhar,
  /// a lista continua funcionando, só sem os indicadores.
  Future<void> _carregarMarcacoes(List<String> ids) async {
    try {
      final novas = await _interacoes.marcacoes(ids);
      if (!mounted) return;
      setState(() => _marcacoes.addAll(novas));
    } catch (_) {}
  }

  void _abrirDetalhe(Transacao t) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetalheTransacaoScreen(
          transacao: t,
          marcacao: _marcacoes[t.id] ?? const Marcacao(),
          onAlterada: (m) {
            if (mounted) setState(() => _marcacoes[t.id] = m);
          },
        ),
      ),
    );
  }

  Future<void> _recomecar() async {
    if (_carregando) return;
    setState(() {
      _itens.clear();
      _marcacoes.clear();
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
              final t = _itens[i];
              return _ItemTransacao(
                transacao: t,
                marcacao: _marcacoes[t.id] ?? const Marcacao(),
                onTap: () => _abrirDetalhe(t),
              );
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
  final Marcacao marcacao;
  final VoidCallback onTap;

  const _ItemTransacao({
    required this.transacao,
    required this.marcacao,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = transacao;
    final cor = t.isReceita
        ? const Color(0xFF1B7F4B)
        : Theme.of(context).colorScheme.error;
    final data = Formatadores.data(t.data);
    final situacao = t.isConcluida ? '' : ' · ${t.status.name}';

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: cor.withValues(alpha: 0.12),
        child: Icon(t.isReceita ? Icons.add : Icons.remove, color: cor),
      ),
      title: Text(t.descricao ?? t.categoria),
      subtitle: Row(
        children: [
          Flexible(
            child: Text(
              '$data · ${t.formaPagamento}$situacao',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (marcacao.conferida) ...[
            const SizedBox(width: 6),
            const Icon(Icons.check_circle, size: 16, color: Color(0xFF1B7F4B)),
          ],
          if (marcacao.anotacoes > 0) ...[
            const SizedBox(width: 6),
            const Icon(Icons.chat_bubble_outline, size: 15),
            Text(' ${marcacao.anotacoes}'),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${t.isReceita ? '+' : '−'} ${Formatadores.moeda(t.valor)}',
            style: TextStyle(
              color: cor,
              fontWeight: FontWeight.w600,
              decoration: t.status == StatusTransacao.cancelada
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
          const SizedBox(width: 4),
          // Indica que dá para tocar e abrir o detalhe (conferir e anotar).
          Icon(
            Icons.chevron_right,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
