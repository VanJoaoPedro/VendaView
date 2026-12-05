from fastapi import Depends, FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware

from banco import consultar
from seguranca import usuario_logado

app = FastAPI(title="VendaView - Serviço de Transações")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"]
)

@app.get("/saude")
def saude():
    consulta = "SELECT 1"
    return {"status": "ok"}

@app.get('/resumo/publico')
def resumo_publico():
    linhas = consultar(
        """
        SELECT forma_pagamento AS forma, SUM(valor) AS total
        FROM transacoes
        WHERE tipo = 'receita' AND status = 'concluida'
        GROUP BY forma_pagamento
        ORDER BY total DESC
        """   
    )
    soma = sum(float(l['total']) for l in linhas)
    return {
        "formasPagamento":[
            {
                "forma": l["forma"],
                "percentual": round(float(l["total"]) / soma * 100, 1) if soma else 0,

            }
            for l in linhas
        ]
    }

@app.get("/resumo")
def resumo(_usuario: dict = Depends(usuario_logado)):
    """Tudo o que o painel do usuário logado mostra."""
    totais = consultar(
        """
        SELECT
          COALESCE(SUM(CASE WHEN tipo = 'receita' AND status = 'concluida' THEN valor END), 0) AS receitas,
          COALESCE(SUM(CASE WHEN tipo = 'despesa' AND status = 'concluida' THEN valor END), 0) AS despesas,
          COALESCE(SUM(CASE WHEN tipo = 'receita' AND status = 'cancelada' THEN valor END), 0) AS perdidas,
          COALESCE(SUM(CASE WHEN tipo = 'receita' AND status = 'pendente'  THEN valor END), 0) AS em_andamento
        FROM transacoes
        """
    )[0]
    receitas = float(totais["receitas"])
    despesas = float(totais["despesas"])
    saldo = receitas - despesas

    por_mes = consultar(
        """
        SELECT DATE_FORMAT(data, '%Y-%m') AS mes,
               COALESCE(SUM(CASE WHEN tipo = 'receita' THEN valor END), 0) AS receitas,
               COALESCE(SUM(CASE WHEN tipo = 'despesa' THEN valor END), 0) AS despesas
        FROM transacoes
        WHERE status = 'concluida'
        GROUP BY mes
        ORDER BY mes
        """
    )
    por_categoria = consultar(
        """
        SELECT categoria, SUM(valor) AS valor
        FROM transacoes
        WHERE tipo = 'despesa' AND status = 'concluida'
        GROUP BY categoria
        ORDER BY valor DESC
        """
    )
    por_forma = consultar(
        """
        SELECT forma_pagamento AS forma, SUM(valor) AS valor
        FROM transacoes
        WHERE tipo = 'receita' AND status = 'concluida'
        GROUP BY forma_pagamento
        ORDER BY valor DESC
        """
    )

    return {
        "totalReceitas": receitas,
        "totalDespesas": despesas,
        "saldo": round(saldo, 2),
        "margem": round(saldo / receitas * 100, 1) if receitas else 0,
        "vendasPerdidas": float(totais["perdidas"]),
        "vendasEmAndamento": float(totais["em_andamento"]),
        "porMes": [
            {"mes": m["mes"], "receitas": float(m["receitas"]), "despesas": float(m["despesas"])}
            for m in por_mes
        ],
        "despesasPorCategoria": [
            {"categoria": c["categoria"], "valor": float(c["valor"])} for c in por_categoria
        ],
        "receitasPorFormaPagamento": [
            {"forma": f["forma"], "valor": float(f["valor"])} for f in por_forma
        ],
    }


@app.get("/transacoes")
def listar_transacoes(
    pagina: int = Query(1, ge=1),
    tamanho: int = Query(20, ge=1, le=100),
    _usuario: dict = Depends(usuario_logado),
):

    total = consultar("SELECT COUNT(*) AS n FROM transacoes")[0]["n"]
    itens = consultar(
        """
        SELECT id, tipo, valor, data, categoria,
               forma_pagamento AS formaPagamento, status, descricao
        FROM transacoes
        ORDER BY data DESC, id DESC
        LIMIT %s OFFSET %s
        """,
        (tamanho, (pagina - 1) * tamanho),
    )
    for item in itens:
        item["valor"] = float(item["valor"])
        item["data"] = item["data"].isoformat()

    return {
        "pagina": pagina,
        "tamanho": tamanho,
        "total": total,
        "temMais": pagina * tamanho < total,
        "itens": itens,
    }