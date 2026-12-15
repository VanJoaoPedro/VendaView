import os

import pymysql


def conectar():
    return pymysql.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "vendaview"),
        password=os.getenv("DB_PASSWORD", "vendaview123"),
        database=os.getenv("DB_NAME", "vendaview"),
        charset="utf8mb4",
        cursorclass=pymysql.cursors.DictCursor,
    )


def consultar(sql, parametros=None):
    conexao = conectar()
    try:
        with conexao.cursor() as cursor:
            cursor.execute(sql, parametros)
            return cursor.fetchall()
    finally:
        conexao.close()


def executar(sql, parametros=None):
    conexao = conectar()
    try:
        with conexao.cursor() as cursor:
            afetadas = cursor.execute(sql, parametros)
        conexao.commit()
        return afetadas
    finally:
        conexao.close()