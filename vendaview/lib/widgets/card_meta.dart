import 'package:flutter/material.dart';

import '../models/interacao.dart';
import '../models/resumo_financeiro.dart';
import '../services/interacao_service.dart';
import '../utils/formatadores.dart';

/// Meta de faturamento mensal e atividade do usuário logado.
///
/// A meta é de cada usuário e fica salva no serviço de interações.
/// O progresso é comparado com as receitas mês a mês do painel.
class CardMeta extends StatefulWidget {
  final Map<DateTime, TotaisMes> porMes;

  const CardMeta({super.key, required this.porMes});

  @override
  State<CardMeta> createState() => _CardMetaState();
}

class _CardMetaState extends State<CardMeta> {
  final _servico = InteracaoService();
  late Future<MeuResumo> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servico.meuResumo();
    // Conferiu, anotou ou mudou a meta em outra tela: busca de novo.
    InteracaoService.alteracoes.addListener(_recarregar);
  }

  @override
  void dispose() {
    InteracaoService.alteracoes.removeListener(_recarregar);
    super.dispose();
  }

  void _recarregar() {
    if (!mounted) return;
    // Primeiro dispara a busca; depois só troca o valor dentro do setState.
    // (Com "=>" o setState receberia um Future, e o Flutter não aceita.)
    final novaBusca = _servico.meuResumo();
    setState(() {
      _futuro = novaBusca;
    });
  }

  Future<void> _editarMeta(double? atual) async {
    final novo = await showDialog<double>(
      context: context,
      builder: (_) => _DialogoMeta(valorAtual: atual),
    );
    if (novo == null) return;
    await _salvar(novo);
  }

  Future<void> _salvar(double? valor) async {
    final mensageiro = ScaffoldMessenger.of(context);
    // Tira da fila avisos antigos, para não aparecerem um atrás do outro.
    mensageiro.clearSnackBars();

    // Só a gravação fica dentro do try: o aviso de erro aparece
    // apenas quando o servidor realmente não salvou.
    try {
      await _servico.salvarMeta(valor);
    } catch (e) {
      debugPrint('Erro ao salvar a meta: $e');
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar a meta.')),
      );
      return;
    }

    if (!mounted) return;
    // Busca a meta de novo no servidor, para o card mostrar o valor atual.
    _recarregar();
    mensageiro.showSnackBar(
      SnackBar(content: Text(valor == null ? 'Meta removida.' : 'Meta salva.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cores.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: FutureBuilder<MeuResumo>(
        future: _futuro,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Row(
              children: [
                const Expanded(
                  child: Text('Não foi possível carregar sua meta.'),
                ),
                TextButton(
                  onPressed: _recarregar,
                  child: const Text('Tentar de novo'),
                ),
              ],
            );
          }
          final meu = snapshot.data!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.flag_outlined, color: cores.onPrimaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Minha meta mensal',
                      style: texto.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cores.onPrimaryContainer,
                      ),
                    ),
                  ),
                  if (meu.meta != null)
                    PopupMenuButton<String>(
                      tooltip: 'Opções da meta',
                      onSelected: (opcao) => opcao == 'editar'
                          ? _editarMeta(meu.meta)
                          : _salvar(null),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'editar',
                          child: Text('Alterar meta'),
                        ),
                        PopupMenuItem(
                          value: 'remover',
                          child: Text('Remover meta'),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (meu.meta == null) ..._semMeta() else ..._comMeta(meu.meta!),
              const Divider(height: 24),
              Row(
                children: [
                  const Icon(Icons.check_circle_outline, size: 18),
                  Text(' ${meu.conferidas} conferidas'),
                  const SizedBox(width: 16),
                  const Icon(Icons.chat_bubble_outline, size: 17),
                  Text(' ${meu.anotacoes} anotações'),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _semMeta() {
    return [
      const Text(
        'Defina quanto você quer faturar por mês e acompanhe aqui '
        'se a loja está alcançando o objetivo.',
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () => _editarMeta(null),
        icon: const Icon(Icons.add),
        label: const Text('Definir meta'),
      ),
    ];
  }

  List<Widget> _comMeta(double meta) {
    final texto = Theme.of(context).textTheme;
    final meses = widget.porMes;
    if (meses.isEmpty) {
      return [Text('Meta: ${Formatadores.moeda(meta)}')];
    }

    final ultimoMes = meses.keys.last;
    final faturado = meses[ultimoMes]!.receitas;
    final progresso = faturado / meta;
    final batidas = meses.values.where((m) => m.receitas >= meta).length;

    return [
      Text(
        Formatadores.moeda(meta),
        style: texto.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: progresso.clamp(0.0, 1.0).toDouble(),
          minHeight: 10,
          color: progresso >= 1 ? const Color(0xFF1B7F4B) : null,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Em ${Formatadores.mes(ultimoMes)}/${ultimoMes.year} (último mês com dados) '
        'a loja faturou ${Formatadores.moeda(faturado)}, '
        '${Formatadores.porcentagem(progresso * 100)} da meta.',
      ),
      const SizedBox(height: 4),
      Text('Meta alcançada em $batidas de ${meses.length} meses.'),
    ];
  }
}

class _DialogoMeta extends StatefulWidget {
  final double? valorAtual;

  const _DialogoMeta({this.valorAtual});

  @override
  State<_DialogoMeta> createState() => _DialogoMetaState();
}

class _DialogoMetaState extends State<_DialogoMeta> {
  late final _campo = TextEditingController(
    text: widget.valorAtual?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
  );
  String? _erro;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _confirmar() {
    final valor = Formatadores.lerValor(_campo.text);
    if (valor == null || valor <= 0) {
      setState(() => _erro = 'Digite um valor maior que zero');
      return;
    }
    Navigator.of(context).pop(valor);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Meta de faturamento mensal'),
      content: TextField(
        controller: _campo,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: (_) => _confirmar(),
        decoration: InputDecoration(
          prefixText: 'R\$ ',
          hintText: '15.000,00',
          errorText: _erro,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _confirmar, child: const Text('Salvar')),
      ],
    );
  }
}
