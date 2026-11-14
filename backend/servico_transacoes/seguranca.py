"""Confere o token de login enviado pelo app.

O token é gerado pelo serviço de autenticação. Os dois serviços usam o mesmo
JWT_SEGREDO, então este serviço consegue validar o token sozinho.
"""
import os

import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

SEGREDO = os.getenv("JWT_SEGREDO", "troque-este-segredo")

_bearer = HTTPBearer(auto_error=False)


def usuario_logado(credenciais: HTTPAuthorizationCredentials = Depends(_bearer)) -> dict:
    """Use em rotas que só usuários logados podem acessar."""
    if credenciais is None:
        raise HTTPException(status_code=401, detail="Faça login para acessar.")
    try:
        return jwt.decode(credenciais.credentials, SEGREDO, algorithms=["HS256"])
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Sessão expirada. Faça login de novo.")
    except jwt.InvalidTokenError:
        raise HTTPException(status_code=401, detail="Token inválido.")