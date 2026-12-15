"""Senhas (bcrypt) e tokens de login (JWT)."""
import os
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt

SEGREDO = os.getenv("JWT_SEGREDO", "troque-este-segredo")
HORAS_VALIDADE = 8


def gerar_hash(senha: str) -> str:
    """Transforma a senha num hash. A senha em si nunca vai para o banco."""
    return bcrypt.hashpw(senha.encode(), bcrypt.gensalt()).decode()


def senha_confere(senha: str, senha_hash: str) -> bool:
    return bcrypt.checkpw(senha.encode(), senha_hash.encode())


def gerar_token(usuario: dict) -> str:
    """Cria o token que o app vai mandar nas próximas requisições."""
    agora = datetime.now(timezone.utc)
    dados = {
        "sub": usuario["email"],
        "uid": usuario["id"],  # usado pelo serviço de interações
        "nome": usuario["nome"],
        "loja": usuario["loja"],
        "iat": agora,
        "exp": agora + timedelta(hours=HORAS_VALIDADE),
    }
    return jwt.encode(dados, SEGREDO, algorithm="HS256")