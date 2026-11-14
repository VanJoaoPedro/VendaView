-- Executado automaticamente pelo MySQL na PRIMEIRA vez que o container sobe.
SET NAMES utf8mb4;

CREATE TABLE usuarios (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL,
    loja        VARCHAR(100) NOT NULL,
    email       VARCHAR(150) NOT NULL UNIQUE,
    senha_hash  VARCHAR(255) NOT NULL,
    criado_em   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) DEFAULT CHARSET = utf8mb4;

CREATE TABLE transacoes (
    id               VARCHAR(64) PRIMARY KEY,
    tipo             ENUM('receita', 'despesa') NOT NULL,
    valor            DECIMAL(12, 2) NOT NULL,
    data             DATETIME NOT NULL,
    categoria        VARCHAR(60) NOT NULL,
    forma_pagamento  VARCHAR(60) NOT NULL,
    status           ENUM('concluida', 'cancelada', 'pendente') NOT NULL,
    descricao        VARCHAR(255)
) DEFAULT CHARSET = utf8mb4;

-- Deixa rápida a listagem paginada (mais recentes primeiro).
CREATE INDEX idx_transacoes_data ON transacoes (data DESC, id);
