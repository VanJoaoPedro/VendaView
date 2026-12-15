import pymysql
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from banco import consultar, executar
from seguranca import gerar_hash, gerar_token, senha_confere

app = FastAPI(title="VendaView - Serviço de Autenticação")

app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


class Cadastro(BaseModel):
    nome: str = Field(min_length=2, max_length=100)
    loja: str = Field(min_length=2, max_length=100)
    email: str = Field(min_length=5, max_length=150)
    senha: str = Field(min_length=6, max_length=72)


class Login(BaseModel):
    email: str
    senha: str


@app.get("/saude")
def saude():
    consultar("SELECT 1")
    return {"status": "ok"}


@app.post("/cadastro", status_code=201)
def cadastrar(dados: Cadastro):
    email = dados.email.strip().lower()
    if "@" not in email:
        raise HTTPException(status_code=422, detail="E-mail inválido.")

    try:
        executar(
            "INSERT INTO usuarios (nome, loja, email, senha_hash) VALUES (%s, %s, %s, %s)",
            (dados.nome.strip(), dados.loja.strip(), email, gerar_hash(dados.senha)),
        )
    except pymysql.err.IntegrityError:
        raise HTTPException(status_code=409, detail="Já existe uma conta com esse e-mail.")

    return {"mensagem": "Conta criada."}


@app.post("/login")
def login(dados: Login):
    linhas = consultar(
        "SELECT id, nome, loja, email, senha_hash FROM usuarios WHERE email = %s",
        (dados.email.strip().lower(),),
    )
    if not linhas or not senha_confere(dados.senha, linhas[0]["senha_hash"]):
        raise HTTPException(status_code=401, detail="E-mail ou senha inválidos.")

    usuario = linhas[0]
    return {
        "token": gerar_token(usuario),
        "usuario": {"nome": usuario["nome"], "loja": usuario["loja"], "email": usuario["email"]},
    }