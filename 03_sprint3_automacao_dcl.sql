/* ============================================================================
   HOMOLOGAÇÃO TÉCNICA: TECHMART CORPORATE SYSTEMS (db_techmart)
   CANDIDATO: Guilherme Tomaz Camara
   TURMA: 1DEV | DATA: 09/12/2026
   ARQUIVO: 03_sprint3_automacao_dcl.sql
   ============================================================================ */

USE db_techmart;

-- Limpeza prévia para reexecução limpa
DROP PROCEDURE IF EXISTS sp_aplicar_desconto_categoria;
DROP FUNCTION IF EXISTS fn_classificar_fidelidade_cliente;
DROP TRIGGER IF EXISTS trg_itens_pedido_before_insert;
DROP TRIGGER IF EXISTS trg_itens_pedido_after_insert;
DROP TRIGGER IF EXISTS trg_itens_pedido_after_delete;

-- ============================================================================
-- PARTE 3.1: AUTOMAÇÃO DE PROCESSOS COMERCIAIS
-- ============================================================================
DELIMITER //

-- 1. Campanha Promocional Automatizada
CREATE PROCEDURE sp_aplicar_desconto_categoria (
    IN p_id_categoria INT,
    IN p_percentual_desconto DECIMAL(5,2)
)
BEGIN
    DECLARE v_qtd_afetada INT DEFAULT 0;

    -- Trava de segurança: recusa <= 0% ou > 50%
    IF p_percentual_desconto <= 0 OR p_percentual_desconto > 50 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERRO DE SEGURANÇA: O percentual de desconto deve ser maior que 0% e no máximo 50%.';
    END IF;

    -- Aplica o desconto nos produtos da categoria
    UPDATE produtos
    SET preco_unitario = preco_unitario - (preco_unitario * (p_percentual_desconto / 100))
    WHERE id_categoria = p_id_categoria;

    -- Captura quantos produtos tiveram o preço remarcado
    SET v_qtd_afetada = ROW_COUNT();

    -- Registra no livro de auditoria
    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'PROMOCAO_CATEGORIA',
        CONCAT('Desconto de ', p_percentual_desconto, '% aplicado na categoria ID ', p_id_categoria, '. Produtos remarcados: ', v_qtd_afetada),
        USER()
    );
END //

-- 2. Classificador Automático de Clientes
CREATE FUNCTION fn_classificar_fidelidade_cliente (
    p_id_cliente INT
)
RETURNS VARCHAR(30)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total_gasto DECIMAL(10,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(valor_total), 0.00)
    INTO v_total_gasto
    FROM pedidos
    WHERE id_cliente = p_id_cliente;

    IF v_total_gasto > 10000.00 THEN
        RETURN 'DIAMANTE';
    ELSEIF v_total_gasto >= 2000.00 AND v_total_gasto <= 10000.00 THEN
        RETURN 'OURO';
    ELSEIF v_total_gasto >= 1.00 AND v_total_gasto < 2000.00 THEN
        RETURN 'PRATA';
    ELSE
        RETURN 'PROSPECT (SEM COMPRAS)';
    END IF;
END //

-- ============================================================================
-- PARTE 3.2: BLINDAGEM REATIVA DE ESTOQUE E FATURAMENTO (TRIGGERS)
-- ============================================================================

-- 1. Barreira Contra Furo de Estoque + Preenchimento Automático de Preço
CREATE TRIGGER trg_itens_pedido_before_insert
BEFORE INSERT ON itens_pedido
FOR EACH ROW
BEGIN
    DECLARE v_estoque_atual INT;
    DECLARE v_preco_oficial DECIMAL(10,2);

    SELECT quantidade_estoque, preco_unitario
    INTO v_estoque_atual, v_preco_oficial
    FROM produtos
    WHERE id_produto = NEW.id_produto;

    -- Bloqueia se quantidade pedida exceder o estoque disponível
    IF NEW.quantidade > v_estoque_atual THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ESTOQUE INSUFICIENTE: A quantidade solicitada excede o saldo disponível na prateleira.';
    END IF;

    -- Preenche com o preço oficial de tabela se informado zero ou nulo
    IF NEW.preco_unitario IS NULL OR NEW.preco_unitario <= 0 THEN
        SET NEW.preco_unitario = v_preco_oficial;
    END IF;
END //

-- 2. Baixa de Prateleira, Atualização do Total do Pedido e Auditoria
CREATE TRIGGER trg_itens_pedido_after_insert
AFTER INSERT ON itens_pedido
FOR EACH ROW
BEGIN
    -- Desconta do estoque
    UPDATE produtos
    SET quantidade_estoque = quantidade_estoque - NEW.quantidade
    WHERE id_produto = NEW.id_produto;

    -- Soma o valor do item ao total do pedido
    UPDATE pedidos
    SET valor_total = COALESCE(valor_total, 0.00) + (NEW.quantidade * NEW.preco_unitario)
    WHERE id_pedido = NEW.id_pedido;

    -- Grava registro no log de auditoria
    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'BAIXA_ESTOQUE_VENDA',
        CONCAT('Baixa de ', NEW.quantidade, ' un. do produto ID ', NEW.id_produto, ' no pedido ID ', NEW.id_pedido),
        USER()
    );
END //

-- 3. Devolução de Mercadoria / Estorno (AFTER DELETE)
CREATE TRIGGER trg_itens_pedido_after_delete
AFTER DELETE ON itens_pedido
FOR EACH ROW
BEGIN
    -- Devolve unidades ao estoque
    UPDATE produtos
    SET quantidade_estoque = quantidade_estoque + OLD.quantidade
    WHERE id_produto = OLD.id_produto;

    -- Abate o valor do total do pedido
    UPDATE pedidos
    SET valor_total = COALESCE(valor_total, 0.00) - (OLD.quantidade * OLD.preco_unitario)
    WHERE id_pedido = OLD.id_pedido;

    -- Grava registro de estorno no log de auditoria
    INSERT INTO log_auditoria_operacoes (tipo_operacao, descricao, usuario_banco)
    VALUES (
        'ESTORNO_ITEM_PEDIDO',
        CONCAT('Estorno de ', OLD.quantidade, ' un. do produto ID ', OLD.id_produto, ' removido do pedido ID ', OLD.id_pedido),
        USER()
    );
END //

DELIMITER ;

-- ============================================================================
-- PARTE 3.3: PERFIS DE ACESSO E SEGURANÇA DA INFORMAÇÃO (DCL)
-- ============================================================================
DROP USER IF EXISTS 'admin_dba'@'localhost';
DROP USER IF EXISTS 'gerente_comercial'@'localhost';
DROP USER IF EXISTS 'operador_pdv'@'localhost';

-- 1. Administrador do Banco
CREATE USER 'admin_dba'@'localhost' IDENTIFIED BY 'Dba@Tech2026';
GRANT ALL PRIVILEGES ON db_techmart.* TO 'admin_dba'@'localhost' WITH GRANT OPTION;

-- 2. Gerente Comercial
CREATE USER 'gerente_comercial'@'localhost' IDENTIFIED BY 'Gerente@2026';
GRANT SELECT ON db_techmart.* TO 'gerente_comercial'@'localhost';
GRANT UPDATE ON db_techmart.produtos TO 'gerente_comercial'@'localhost';
GRANT EXECUTE ON PROCEDURE db_techmart.sp_aplicar_desconto_categoria TO 'gerente_comercial'@'localhost';
GRANT EXECUTE ON FUNCTION db_techmart.fn_classificar_fidelidade_cliente TO 'gerente_comercial'@'localhost';

-- 3. Operador de Caixa
CREATE USER 'operador_pdv'@'localhost' IDENTIFIED BY 'Pdv@2026';
GRANT SELECT ON db_techmart.produtos TO 'operador_pdv'@'localhost';
GRANT SELECT ON db_techmart.clientes TO 'operador_pdv'@'localhost';
GRANT SELECT, INSERT ON db_techmart.pedidos TO 'operador_pdv'@'localhost';
GRANT SELECT, INSERT ON db_techmart.itens_pedido TO 'operador_pdv'@'localhost';

FLUSH PRIVILEGES;

-- 4. Ajuste de Auditoria (Remove alteração direta na tabela produtos do gerente)
REVOKE UPDATE ON db_techmart.produtos FROM 'gerente_comercial'@'localhost';
FLUSH PRIVILEGES;

-- ============================================================================
-- BLOCO DE TESTES E HOMOLOGAÇÃO (COM SEUS DADOS DA SPRINT 2)
-- ============================================================================

-- Teste 1: Classificador de Fidelidade com os seus clientes reais
-- (101 = DIAMANTE [14.500], 103 = OURO [3.000], 102 = PRATA, 105 = PROSPECT)
SELECT 
    id_cliente,
    nome,
    fn_classificar_fidelidade_cliente(id_cliente) AS selo_fidelidade
FROM clientes
ORDER BY id_cliente;

-- Teste 2: Aplicar desconto válido de 10% na categoria 2 (Periféricos: Mouse 200 -> 180, Teclado 400 -> 360)
CALL sp_aplicar_desconto_categoria(2, 10.00);
SELECT * FROM produtos WHERE id_categoria = 2;

-- Teste 3: Tentar desconto abusivo (deve retornar erro 45000)
-- CALL sp_aplicar_desconto_categoria(2, 60.00);

-- Teste 4: Abrir pedido 5007 e lançar item sem preço (0.00) para testar preenchimento automático e baixa de estoque
INSERT INTO pedidos (id_pedido, id_filial, id_colaborador, id_cliente) VALUES (5007, 10, 4, 105);
INSERT INTO itens_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES (5007, 1006, 2, 0.00);

-- Conferir estoque do produto 1006 (era 25, cai para 23) e valor_total do pedido 5007 (sobe para 1600.00)
SELECT id_produto, nome, preco_unitario, quantidade_estoque FROM produtos WHERE id_produto = 1006;
SELECT * FROM pedidos WHERE id_pedido = 5007;

-- Teste 5: Excluir o item do pedido 5007 para testar devolução automática ao estoque e abate do total
DELETE FROM itens_pedido WHERE id_pedido = 5007 AND id_produto = 1006;
SELECT id_produto, nome, quantidade_estoque FROM produtos WHERE id_produto = 1006; -- Volta para 25
SELECT * FROM pedidos WHERE id_pedido = 5007; -- Volta para 0.00

-- Conferir todos os registros gravados na auditoria
SELECT * FROM log_auditoria_operacoes;

-- ============================================================================
-- PARTE 3.4: PLANO DE CONTINGÊNCIA CONTRA DESASTRES (TERMINAL / CMD)
-- ============================================================================
/*
-- 1. Exportar banco completo (incluindo procedures, functions e triggers):
mysqldump -u root -p --routines --triggers --events --databases db_techmart > backup_db_techmart_full.sql

-- 2. Simular pane catastrófica (no MySQL):
DROP DATABASE db_techmart;

-- 3. Restaurar banco completo a partir do arquivo gerado (no Terminal / CMD):
mysql -u root -p < backup_db_techmart_full.sql

-- 4. Comprovar restauração (no MySQL):
USE db_techmart;
SHOW TABLES;
SHOW PROCEDURE STATUS WHERE Db = 'db_techmart';
SHOW FUNCTION STATUS WHERE Db = 'db_techmart';
SHOW TRIGGERS;
*/
