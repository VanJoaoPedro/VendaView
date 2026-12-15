
from typing import List

import pymysql
from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from banco import consultar, executar
from seguranca import id_do_usuario

app = FastAPI(title="VendaView - Serviço de Interações")

app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.middleware("http")
async def sem_cache(request, chamar_rota):
    """Os dados mudam a cada ação do usuário: o navegador nunca deve
    reaproveitar uma resposta antiga (ex.: a meta depois de removida)."""
    resposta = await chamar_rota(request)
    resposta.headers["Cache-Control"] = "no-store"
    return resposta


class NovaAnotacao(BaseModel):
    texto: str = Field(min_length=1, max_length=500)


class Meta(BaseModel):
    valor: float = Field(gt=0, le=9_999_999_999)


def _transacao_existe(transacao_id: str) -> None:
    if not consultar("SELECT 1 FROM transacoes WHERE id = %s", (transacao_id,)):
        raise HTTPException(status_code=404, detail="Transação não encontrada.")


@app.get("/saude")
def saude():
    consultar("SELECT 1")
    return {"status": "ok"}


# ---------------------------------------------------------------- marcações
@app.get("/marcacoes")
def marcacoes(
    ids: List[str] = Query(..., max_length=100),
    usuario_id: int = Depends(id_do_usuario),
):
    """Para uma página da lista: quais transações o usuário conferiu e
    quantas anotações ele fez em cada uma."""
    marcadores = ", ".join(["%s"] * len(ids))
    conferidas = consultar(
        f"SELECT transacao_id FROM conferidas WHERE usuario_id = %s AND transacao_id IN ({marcadores})",
        (usuario_id, *ids),
    )
    anotacoes = consultar(
        f"""
        SELECT transacao_id, COUNT(*) AS n FROM anotacoes
        WHERE usuario_id = %s AND transacao_id IN ({marcadores})
        GROUP BY transacao_id
        """,
        (usuario_id, *ids),
    )
    ids_conferidos = {c["transacao_id"] for c in conferidas}
    contagem = {a["transacao_id"]: a["n"] for a in anotacoes}

    return {
        transacao_id: {
            "conferida": transacao_id in ids_conferidos,
            "anotacoes": contagem.get(transacao_id, 0),
        }
        for transacao_id in ids
    }


# ---------------------------------------------------------------- conferidas
@app.put("/transacoes/{transacao_id}/conferida", status_code=204)
def conferir(transacao_id: str, usuario_id: int = Depends(id_do_usuario)):
    _transacao_existe(transacao_id)
    executar(
        "INSERT IGNORE INTO conferidas (usuario_id, transacao_id) VALUES (%s, %s)",
        (usuario_id, transacao_id),
    )


@app.delete("/transacoes/{transacao_id}/conferida", status_code=204)
def desconferir(transacao_id: str, usuario_id: int = Depends(id_do_usuario)):
    executar(
        "DELETE FROM conferidas WHERE usuario_id = %s AND transacao_id = %s",
        (usuario_id, transacao_id),
    )


# ---------------------------------------------------------------- anotações
@app.get("/transacoes/{transacao_id}/anotacoes")
def listar_anotacoes(transacao_id: str, usuario_id: int = Depends(id_do_usuario)):
    # O JOIN com "usuarios" traz o nome de quem escreveu cada anotação.
    linhas = consultar(
        """
        SELECT a.id, a.texto, a.criado_em, u.nome AS autor
        FROM anotacoes a
        JOIN usuarios u ON u.id = a.usuario_id
        WHERE a.usuario_id = %s AND a.transacao_id = %s
        ORDER BY a.criado_em DESC, a.id DESC
        """,
        (usuario_id, transacao_id),
    )
    return [
        {
            "id": l["id"],
            "texto": l["texto"],
            "autor": l["autor"],
            # O MySQL do container guarda as datas em UTC; o "Z" avisa isso ao app.
            "criadoEm": l["criado_em"].isoformat() + "Z",
        }
        for l in linhas
    ]


@app.post("/transacoes/{transacao_id}/anotacoes", status_code=201)
def anotar(transacao_id: str, dados: NovaAnotacao, usuario_id: int = Depends(id_do_usuario)):
    texto = dados.texto.strip()
    if not texto:
        raise HTTPException(status_code=422, detail="A anotação está vazia.")
    _transacao_existe(transacao_id)
    try:
        executar(
            "INSERT INTO anotacoes (usuario_id, transacao_id, texto) VALUES (%s, %s, %s)",
            (usuario_id, transacao_id, texto),
        )
    except pymysql.err.IntegrityError:
        raise HTTPException(status_code=401, detail="Usuário não encontrado. Faça login de novo.")
    return {"mensagem": "Anotação salva."}


@app.delete("/anotacoes/{anotacao_id}", status_code=204)
def apagar_anotacao(anotacao_id: int, usuario_id: int = Depends(id_do_usuario)):
    # O "usuario_id = %s" garante que ninguém apaga a anotação de outra pessoa.
    apagadas = executar(
        "DELETE FROM anotacoes WHERE id = %s AND usuario_id = %s",
        (anotacao_id, usuario_id),
    )
    if apagadas == 0:
        raise HTTPException(status_code=404, detail="Anotação não encontrada.")


# ---------------------------------------------------------------- meta mensal
@app.get("/meu-resumo")
def meu_resumo(usuario_id: int = Depends(id_do_usuario)):
    """O que o painel mostra sobre a atividade do próprio usuário."""
    meta = consultar("SELECT valor FROM metas WHERE usuario_id = %s", (usuario_id,))
    conferidas = consultar(
        "SELECT COUNT(*) AS n FROM conferidas WHERE usuario_id = %s", (usuario_id,)
    )[0]["n"]
    anotacoes = consultar(
        "SELECT COUNT(*) AS n FROM anotacoes WHERE usuario_id = %s", (usuario_id,)
    )[0]["n"]
    return {
        "meta": float(meta[0]["valor"]) if meta else None,
        "conferidas": conferidas,
        "anotacoes": anotacoes,
    }


@app.put("/meta")
def salvar_meta(dados: Meta, usuario_id: int = Depends(id_do_usuario)):
    try:
        executar(
            """
            INSERT INTO metas (usuario_id, valor) VALUES (%s, %s)
            ON DUPLICATE KEY UPDATE valor = VALUES(valor)
            """,
            (usuario_id, round(dados.valor, 2)),
        )
    except pymysql.err.IntegrityError:
        raise HTTPException(status_code=401, detail="Usuário não encontrado. Faça login de novo.")
    return {"meta": round(dados.valor, 2)}


@app.delete("/meta", status_code=204)
def remover_meta(usuario_id: int = Depends(id_do_usuario)):
    executar("DELETE FROM metas WHERE usuario_id = %s", (usuario_id,))