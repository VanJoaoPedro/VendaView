// Dados que pertencem ao usuário logado (vêm do serviço de interações).

/// O que o usuário já fez numa transação da lista.
class Marcacao {
  final bool conferida;
  final int anotacoes;

  const Marcacao({this.conferida = false, this.anotacoes = 0});

  factory Marcacao.fromJson(Map<String, dynamic> json) {
    return Marcacao(
      conferida: json['conferida'] as bool,
      anotacoes: json['anotacoes'] as int,
    );
  }

  Marcacao copyWith({bool? conferida, int? anotacoes}) {
    return Marcacao(
      conferida: conferida ?? this.conferida,
      anotacoes: anotacoes ?? this.anotacoes,
    );
  }
}

/// Um comentário que o usuário escreveu sobre uma transação.
class Anotacao {
  final int id;
  final String texto;
  final String autor;
  final DateTime criadoEm;

  const Anotacao({
    required this.id,
    required this.texto,
    required this.autor,
    required this.criadoEm,
  });

  factory Anotacao.fromJson(Map<String, dynamic> json) {
    return Anotacao(
      id: json['id'] as int,
      texto: json['texto'] as String,
      autor: json['autor'] as String,
      criadoEm: DateTime.parse(json['criadoEm'] as String).toLocal(),
    );
  }
}

/// Meta mensal e contadores de atividade do usuário, para o painel.
class MeuResumo {
  final double? meta;
  final int conferidas;
  final int anotacoes;

  const MeuResumo({this.meta, this.conferidas = 0, this.anotacoes = 0});

  factory MeuResumo.fromJson(Map<String, dynamic> json) {
    return MeuResumo(
      meta: (json['meta'] as num?)?.toDouble(),
      conferidas: json['conferidas'] as int,
      anotacoes: json['anotacoes'] as int,
    );
  }
}
