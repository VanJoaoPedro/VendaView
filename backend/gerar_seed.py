import json
import sys

def texto(valor):
    if valor is None:
        return "NULL"
    valor = str(valor).replace("\\", "\\\\").replace("'", "''")
    return "'" + valor + "'"

def main():
    origem, destino = sys.argv[1], sys.argv[2]
    with open(origem, 'r', encoding='utf-8') as f:
        transacoes = json.load(f)

    linhas = []
    for t in transacoes:
        linhas.append(
            "({id}, {tipo}, {valor}, {data}, {categoria}, {forma}, {status}, {descricao})".format(
                id=texto(t["id"]),
                tipo=texto(t["tipo"]),
                valor=float(t["valor"]),
                # MySQL espera "2018-01-03 11:17:39" (espaço em vez de T)
                data=texto(t["data"].replace("T", " ")),
                categoria=texto(t["categoria"]),
                forma=texto(t["formaPagamento"]),
                status=texto(t["status"]),
                descricao=texto(t.get("descricao")),
            )
        )

    with open(destino, 'w', encoding='utf-8') as f:
        f.write("SET NAMES utf8mb4;\n\n")
        f.write(
            "INSERT INTO transacoes "
            "(id, tipo, valor, data, categoria, forma_pagamento, status, descricao) VALUES\n"
        )
        f.write(",\n".join(linhas))
        f.write(";\n")
    print(f"{len(linhas)} transações gravadas em {destino}")

if __name__ == "__main__":
    main()