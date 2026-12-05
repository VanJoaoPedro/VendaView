import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

class Usuario {
  final String nome;
  final String loja;
  final String email;

  const Usuario({required this.nome, required this.loja, required this.email});

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      nome: json['nome'] as String,
      loja: json['loja'] as String,
      email: json['email'] as String,
    );
  }
}

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._();
  factory AuthService() => _instance;
  AuthService._();

  static const _cabecalhoJson = {'Content-Type': 'application/json'};

  Usuario? _usuario;
  String? _token;

  Usuario? get usuario => _usuario;
  bool get logado => _usuario != null;

  /// Cabeçalho para requisições autenticadas (ex.: serviço de transações).
  Map<String, String> get cabecalhoAutorizacao =>
      _token != null ? {'Authorization': 'Bearer $_token'} : {};

  Future<bool> entrar(String email, String senha) async {
    final resposta = await http
        .post(
          Uri.parse('${Api.auth}/login'),
          headers: _cabecalhoJson,
          body: jsonEncode({'email': email, 'senha': senha}),
        )
        .timeout(Api.limiteTempo);

    if (resposta.statusCode == 401) return false;
    if (resposta.statusCode != 200) {
      throw Exception('Falha ao entrar: ${resposta.statusCode}');
    }

    final dados =
        jsonDecode(utf8.decode(resposta.bodyBytes)) as Map<String, dynamic>;
    _token = dados['token'] as String;
    _usuario = Usuario.fromJson(dados['usuario'] as Map<String, dynamic>);
    notifyListeners();
    return true;
  }

  void sair() {
    _usuario = null;
    _token = null;
    notifyListeners();
  }

  Future<bool> cadastrar({
    required String nome,
    required String loja,
    required String email,
    required String senha,
  }) async {
    final resposta = await http
        .post(
          Uri.parse('${Api.auth}/cadastro'),
          headers: _cabecalhoJson,
          body: jsonEncode({
            'nome': nome,
            'loja': loja,
            'email': email,
            'senha': senha,
          }),
        )
        .timeout(Api.limiteTempo);

    if (resposta.statusCode == 409) return false;
    if (resposta.statusCode != 201) {
      throw Exception('Falha ao cadastrar: ${resposta.statusCode}');
    }
    return true;
  }
}
