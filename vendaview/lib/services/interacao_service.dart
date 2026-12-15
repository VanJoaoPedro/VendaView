import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/interacao.dart';
import 'api.dart';
import 'auth_service.dart';

/// Conversa com o serviço de interações (porta 8003).
///
/// Todas as chamadas mandam o token de login. O back-end descobre pelo token
/// QUEM é o usuário, e cada um só vê e altera os próprios dados.
class InteracaoService {
  final _auth = AuthService();

  /// Muda sempre que o usuário grava algo. O painel escuta para se atualizar.
  static final alteracoes = ValueNotifier<int>(0);

  Map<String, String> get _cabecalho => {
    ..._auth.cabecalhoAutorizacao,
    'Content-Type': 'application/json',
  };

  Uri _url(String caminho, [Map<String, dynamic>? parametros]) =>
      Uri.parse('${Api.interacoes}$caminho')
          .replace(queryParameters: parametros);

  /// Conferida + número de anotações de cada transação de uma página da lista.
  Future<Map<String, Marcacao>> marcacoes(List<String> ids) async {
    if (ids.isEmpty) return {};
    final resposta = await http
        .get(_url('/marcacoes', {'ids': ids}), headers: _cabecalho)
        .timeout(Api.limiteTempo);
    final json = _corpo(resposta) as Map<String, dynamic>;
    return {
      for (final e in json.entries)
        e.key: Marcacao.fromJson(e.value as Map<String, dynamic>),
    };
  }

  Future<void> definirConferida(String transacaoId, bool conferida) async {
    final url = _url(
      '/transacoes/${Uri.encodeComponent(transacaoId)}/conferida',
    );
    final resposta = conferida
        ? await http.put(url, headers: _cabecalho).timeout(Api.limiteTempo)
        : await http.delete(url, headers: _cabecalho).timeout(Api.limiteTempo);
    _corpo(resposta);
    alteracoes.value++;
  }

  Future<List<Anotacao>> anotacoes(String transacaoId) async {
    final resposta = await http
        .get(
          _url('/transacoes/${Uri.encodeComponent(transacaoId)}/anotacoes'),
          headers: _cabecalho,
        )
        .timeout(Api.limiteTempo);
    return [
      for (final item in _corpo(resposta) as List)
        Anotacao.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> anotar(String transacaoId, String texto) async {
    final resposta = await http
        .post(
          _url('/transacoes/${Uri.encodeComponent(transacaoId)}/anotacoes'),
          headers: _cabecalho,
          body: jsonEncode({'texto': texto}),
        )
        .timeout(Api.limiteTempo);
    _corpo(resposta);
    alteracoes.value++;
  }

  Future<void> apagarAnotacao(int anotacaoId) async {
    final resposta = await http
        .delete(_url('/anotacoes/$anotacaoId'), headers: _cabecalho)
        .timeout(Api.limiteTempo);
    _corpo(resposta);
    alteracoes.value++;
  }

  Future<MeuResumo> meuResumo() async {
    final resposta = await http
        .get(_url('/meu-resumo'), headers: _cabecalho)
        .timeout(Api.limiteTempo);
    return MeuResumo.fromJson(_corpo(resposta) as Map<String, dynamic>);
  }

  /// [valor] nulo remove a meta.
  Future<void> salvarMeta(double? valor) async {
    final resposta = valor == null
        ? await http
              .delete(_url('/meta'), headers: _cabecalho)
              .timeout(Api.limiteTempo)
        : await http
              .put(
                _url('/meta'),
                headers: _cabecalho,
                body: jsonEncode({'valor': valor}),
              )
              .timeout(Api.limiteTempo);
    _corpo(resposta);
    alteracoes.value++;
  }

  /// Confere a resposta e devolve o JSON (ou null quando não há corpo).
  dynamic _corpo(http.Response resposta) {
    if (resposta.statusCode == 401) {
      // Token expirado ou inválido: volta para o modo visitante.
      _auth.sair();
      throw Exception('Sessão expirada. Faça login novamente.');
    }
    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw Exception('Falha no serviço de interações: ${resposta.statusCode}');
    }
    if (resposta.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(resposta.bodyBytes));
  }
}
