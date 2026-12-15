import 'package:flutter/material.dart';

import '../models/interacao.dart';
import '../models/transacao.dart';
import '../services/auth_service.dart';
import '../services/interacao_service.dart';
import '../utils/formatadores.dart';

/// Detalhe de uma transação, só para quem está logado.
///
/// Aqui o usuário marca a transação como conferida e escreve anotações.
/// Tudo fica salvo no back-end, no nome de quem está logado.
class DetalheTransacaoScreen extends StatefulWidget {
  final Transacao transacao;
  final Marcacao marcacao;

  /// Avisa a lista quando a marcação muda, para ela se atualizar.
  final ValueChanged<Marcacao> onAlterada;

  const DetalheTransacaoScreen({
    super.key,
    required this.transacao,
    required this.marcacao,
    required this.onAlterada,
  });

  @override
  State<DetalheTransacaoScreen> createState() => _DetalheTransacaoScreenState();
}

class _DetalheTransacaoScreenState extends State<DetalheTransacaoScreen> {
  final _servico = InteracaoService();
  final _campoTexto = TextEditingController();

  late Marcacao _marcacao = widget.marcacao;
  List<Anotacao> _anotacoes = [];
  bool _carregando = true;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregarAnotacoes();
  }

  @override
  void dispose() {
    _campoTexto.dispose();
    super.dispose();
  }

  void _atualizarMarcacao(Marcacao nova) {
    setState(() => _marcacao = nova);
    widget.onAlterada(nova);
  }

  Future<void> _carregarAnotacoes() async {
    // Na primeira carga (initState) o estado já começa "carregando",
    // e setState ali não é permitido.
    if (!_carregando || _erro != null) {
      setState(() {
        _carregando = true;
        _erro = null;
      });
    }
    try {
      final lista = await _servico.anotacoes(widget.transacao.id);
      if (!mounted) return;
      setState(() {
        _anotacoes = lista;
        _carregando = false;
      });
      _atualizarMarcacao(_marcacao.copyWith(anotacoes: lista.length));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível carregar as anotações.';
      });
    }
  }

  Future<void> _alternarConferida(bool conferida) async {
    final anterior = _marcacao;
    // Atualiza na hora e desfaz se o servidor recusar.
    _atualizarMarcacao(_marcacao.copyWith(conferida: conferida));
    try {
      await _servico.definirConferida(widget.transacao.id, conferida);
    } catch (_) {
      if (!mounted) return;
      _atualizarMarcacao(anterior);
      _avisar('Não foi possível salvar. Tente de novo.');
    }
  }

  Future<void> _anotar() async {
    final texto = _campoTexto.text.trim();
    if (texto.isEmpty || _salvando) return;

    setState(() => _salvando = true);
    try {
      await _servico.anotar(widget.transacao.id, texto);
      _campoTexto.clear();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      await _carregarAnotacoes();
    } catch (_) {
      _avisar('Não foi possível salvar a anotação.');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _apagar(Anotacao anotacao) async {
    try {
      await _servico.apagarAnotacao(anotacao.id);
      if (!mounted) return;
      await _carregarAnotacoes();
    } catch (_) {
      _avisar('Não foi possível apagar a anotação.');
    }
  }

  void _avisar(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.transacao;
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final cor = t.isReceita ? const Color(0xFF1B7F4B) : cores.error;

    return Scaffold(
      appBar: AppBar(title: Text(t.descricao ?? t.categoria)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ---------------------------------------- dados da transação
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cores.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.isReceita ? '+' : '−'} ${Formatadores.moeda(t.valor)}',
                        style: texto.headlineSmall?.copyWith(
                          color: cor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _linha('Data', Formatadores.data(t.data)),
                      _linha('Categoria', t.categoria),
                      _linha('Pagamento', t.formaPagamento),
                      _linha('Situação', t.status.name),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ---------------------------------------- conferida
                Card(
                  margin: EdgeInsets.zero,
                  child: SwitchListTile(
                    value: _marcacao.conferida,
                    onChanged: _alternarConferida,
                    secondary: Icon(
                      _marcacao.conferida
                          ? Icons.check_circle
                          : Icons.check_circle_outline,
                      color: _marcacao.conferida
                          ? const Color(0xFF1B7F4B)
                          : null,
                    ),
                    title: const Text('Conferida'),
                    subtitle: const Text(
                      'Marque quando já tiver revisado esta transação',
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ---------------------------------------- anotações
                Text(
                  'Minhas anotações',
                  style: texto.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Só você vê as anotações que escrever.',
                  style: texto.bodySmall?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                ..._listaAnotacoes(),
              ],
            ),
          ),

          // ---------------------------------------- campo para anotar
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _campoTexto,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _anotar(),
                      decoration: InputDecoration(
                        hintText: 'Escreva uma anotação…',
                        // Mostra quem está logado e vai assinar a anotação.
                        labelText:
                            'Anotando como ${AuthService().usuario?.nome ?? ''}',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: 'Salvar anotação',
                    onPressed: _salvando ? null : _anotar,
                    icon: _salvando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _listaAnotacoes() {
    if (_carregando) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_erro != null) {
      return [
        Text(_erro!),
        TextButton.icon(
          onPressed: _carregarAnotacoes,
          icon: const Icon(Icons.refresh),
          label: const Text('Tentar novamente'),
        ),
      ];
    }
    if (_anotacoes.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text('Nenhuma anotação ainda.'),
        ),
      ];
    }
    return [
      for (final a in _anotacoes)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(child: Text(_iniciais(a.autor))),
            title: Text(a.texto),
            // Quem escreveu e quando.
            subtitle: Text('${a.autor} · ${Formatadores.dataHora(a.criadoEm)}'),
            trailing: IconButton(
              tooltip: 'Apagar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _apagar(a),
            ),
          ),
        ),
    ];
  }

  /// "Ana Souza" -> "AS"
  String _iniciais(String nome) {
    final partes = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (partes.isEmpty) return '?';
    return partes.take(2).map((p) => p[0].toUpperCase()).join();
  }

  Widget _linha(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              rotulo,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(valor)),
        ],
      ),
    );
  }
}
