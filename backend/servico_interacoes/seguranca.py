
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
        dados = jwt.decode(credenciais.credentials, SEGREDO, algorithms=["HS256"])
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Sessão expirada. Faça login de novo.")
    except jwt.InvalidTokenError:
        raise HTTPException(status_code=401, detail="Token inválido.")

    if "uid" not in dados:
        # Token antigo, de antes do campo "uid" existir.
        raise HTTPException(status_code=401, detail="Sessão expirada. Faça login de novo.")
    return dados


def id_do_usuario(usuario: dict = Depends(usuario_logado)) -> int:
    """Atalho para as rotas que só precisam do id de quem está logado."""
    return int(usuario["uid"])