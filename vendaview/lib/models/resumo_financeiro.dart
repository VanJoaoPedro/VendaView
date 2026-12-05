class TotaisMes {
  final double receitas;
  final double despesas;

  const TotaisMes({required this.receitas, required this.despesas});

  double get saldo => receitas - despesas;
}

class ResumoFinanceiro {
  final double totalReceitas;
  final double totalDespesas;
  final double saldo;
  final double margem;
  final double vendasPerdidas;
  final double vendasEmAndamento;
  final Map<DateTime, TotaisMes> porMes;
  final Map<String, double> despesasPorCategoria;
  /// No resumo público, os valores por forma de pagamento são percentuais
  /// (em ordem decrescente) e os demais campos ficam zerados.
  final Map<String, double> receitasPorFormaPagamento;

  /// true quando veio de /resumo/publico (modo visitante).
  final bool publico;

  const ResumoFinanceiro({
    this.publico = false,
    this.totalReceitas = 0,
    this.totalDespesas = 0,
    this.saldo = 0,
    this.margem = 0,
    this.vendasPerdidas = 0,
    this.vendasEmAndamento = 0,
    this.porMes = const {},
    this.despesasPorCategoria = const {},
    required this.receitasPorFormaPagamento,
  });
  factory ResumoFinanceiro.fromJson(Map<String, dynamic> json) {
    return ResumoFinanceiro(
      totalReceitas: _numero(json['totalReceitas']),
      totalDespesas: _numero(json['totalDespesas']),
      saldo: _numero(json['saldo']),
      margem: _numero(json['margem']),
      vendasPerdidas: _numero(json['vendasPerdidas']),
      vendasEmAndamento: _numero(json['vendasEmAndamento']),
      porMes: {
        for (final m in json['porMes'] as List)
          DateTime.parse('${m['mes']}-01'): TotaisMes(
            receitas: _numero(m['receitas']),
            despesas: _numero(m['despesas']),
          ),
      },
      despesasPorCategoria: {
        for (final c in json['despesasPorCategoria'] as List)
          c['categoria'] as String: _numero(c['valor']),
      },
      receitasPorFormaPagamento: {
        for (final f in json['receitasPorFormaPagamento'] as List)
          f['forma'] as String: _numero(f['valor']),
      },
    );
  }
  factory ResumoFinanceiro.publico(Map<String, dynamic> json) {
    return ResumoFinanceiro(
      publico: true,
      receitasPorFormaPagamento: {
        for (final f in json['formasPagamento'] as List)
          f['forma'] as String: _numero(f['percentual']),
      },
    );
  }

  static double _numero(dynamic valor) => (valor as num).toDouble();
}
