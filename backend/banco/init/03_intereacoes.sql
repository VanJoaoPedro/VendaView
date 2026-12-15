
SET NAMES utf8mb4;


CREATE TABLE anotacoes (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    usuario_id    INT NOT NULL,
    transacao_id  VARCHAR(64) NOT NULL,
    texto         VARCHAR(500) NOT NULL,
    criado_em     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_anotacao_usuario   FOREIGN KEY (usuario_id)   REFERENCES usuarios (id)   ON DELETE CASCADE,
    CONSTRAINT fk_anotacao_transacao FOREIGN KEY (transacao_id) REFERENCES transacoes (id) ON DELETE CASCADE,
    INDEX idx_anotacoes_usuario_transacao (usuario_id, transacao_id)
) DEFAULT CHARSET = utf8mb4;


CREATE TABLE conferidas (
    usuario_id    INT NOT NULL,
    transacao_id  VARCHAR(64) NOT NULL,
    conferida_em  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (usuario_id, transacao_id),
    CONSTRAINT fk_conferida_usuario   FOREIGN KEY (usuario_id)   REFERENCES usuarios (id)   ON DELETE CASCADE,
    CONSTRAINT fk_conferida_transacao FOREIGN KEY (transacao_id) REFERENCES transacoes (id) ON DELETE CASCADE
) DEFAULT CHARSET = utf8mb4;


CREATE TABLE metas (
    usuario_id     INT PRIMARY KEY,
    valor          DECIMAL(12, 2) NOT NULL,
    atualizada_em  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_meta_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id) ON DELETE CASCADE
) DEFAULT CHARSET = utf8mb4;