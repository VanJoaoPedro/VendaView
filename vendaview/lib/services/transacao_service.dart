import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/resumo_financeiro.dart';
import 'api.dart';
import 'auth_service.dart';
import '../models/transacao.dart';

class TransacaoService {
  final _auth = AuthService();

  /// Resumo completo para quem está logado; só o público para visitantes.
  Future<ResumoFinanceiro> carregarResumo() async {
    if (!_auth.logado) return _carregarPublico();

    final resposta = await http
        .get(
          Uri.parse('${Api.transacoes}/resumo'),
          headers: _auth.cabecalhoAutorizacao,
        )
        .timeout(Api.limiteTempo);

    // Token expirado ou inválido: volta para o modo visitante.
    if (resposta.statusCode == 401) {
      _auth.sair();
      return _carregarPublico();
    }
    return ResumoFinanceiro.fromJson(_corpo(resposta));
  }

  Future<ResumoFinanceiro> _carregarPublico() async {
    final resposta = await http
        .get(Uri.parse('${Api.transacoes}/resumo/publico'))
        .timeout(Api.limiteTempo);
    return ResumoFinanceiro.publico(_corpo(resposta));
  }

  Future<PaginaTransacoes> listarTransacoes({
    required int pagina,
    int tamanho = 20,
  }) async {
    final resposta = await http
        .get(
          Uri.parse(
            '${Api.transacoes}/transacoes?pagina=$pagina&tamanho=$tamanho',
          ),
          headers: _auth.cabecalhoAutorizacao,
        )
        .timeout(Api.limiteTempo);
    if (resposta.statusCode == 401) {
      _auth.sair();
      throw Exception("Sessão expirada. Faça login novamente.");
    }
    final json = _corpo(resposta);
    return PaginaTransacoes(
      itens: [
        for (final item in json['itens'] as List)
          Transacao.fromJson(item as Map<String, dynamic>),
      ],
      total: json['total'] as int,
      temMais: json['temMais'] as bool,
    );
  }

  static Map<String, dynamic> _corpo(http.Response resposta) {
    if (resposta.statusCode != 200) {
      throw Exception('Falha ao carregar resumo: ${resposta.statusCode}');
    }
    return jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, dynamic>;
  }
}

class PaginaTransacoes {
  final List<Transacao> itens;
  final int total;
  final bool temMais;

  PaginaTransacoes({
    required this.itens,
    required this.total,
    required this.temMais,
  });
}
