
## ⚙️ ETAPA 3 (SPRINT 3 ): Automação Operacional, Segurança e Contingência

### Parte 3.1: Automação de Processos Comerciais
1. **Campanha Promocional Automatizada (`sp_aplicar_desconto_categoria`)**:
   - Toda semana o setor comercial faz promoções em uma linha de produtos. Para evitar que analistas façam contas manuais, crie uma rotina no banco onde o gestor informe apenas **qual é o código da categoria** e **qual é a porcentagem de desconto desejada**.
   - **Trava de segurança**: A diretoria proíbe descontos zero/negativos ou descontos abusivos maiores que **50%**. Se alguém tentar aplicar um percentual fora dessa faixa, o banco deve recusar a operação e exibir um alerta de erro.
   - Se o percentual for válido, o procedimento deve reduzir o preço de todos os produtos daquela categoria e anotar automaticamente no livro de auditoria (`log_auditoria_operacoes`) quantos produtos tiveram o preço remarcado.
2. **Classificador Automático de Clientes (`fn_classificar_fidelidade_cliente`)**:
   - Os vendedores precisam de uma fórmula rápida que possa ser usada dentro de qualquer consulta de clientes para mostrar o selo de fidelidade do comprador conforme o volume total que ele já gastou na empresa:
     - Acima de R$ 10.000,00 acumulados: **`'DIAMANTE'`**
     - De R$ 2.000,00 até R$ 10.000,00: **`'OURO'`**
     - De R$ 1,00 até R$ 1.999,99: **`'PRATA'`**
     - Clientes sem compras registradas: **`'PROSPECT (SEM COMPRAS)'`**

### Parte 3.2: Blindagem Reativa de Estoque e Faturamento
O sistema precisa reagir sozinho sempre que os operadores de caixa mexerem nos itens de um pedido, sem depender de comandos manuais:
1. **Barreira Contra Furo de Estoque (Antes de registrar o item vendido)**:
   - No exato momento em que um item estiver sendo lançado em um pedido, o banco deve conferir sozinho se há quantidade suficiente daquele produto no estoque. Se o cliente tentar comprar mais unidades do que existe na prateleira, a operação deve ser bloqueada na hora com uma mensagem explicativa.
   - Além disso, se o operador de caixa esquecer de digitar o preço praticado (informando zero ou vazio), o banco deve buscar e preencher automaticamente com o preço oficial de tabela do produto.
2. **Baixa de Prateleira e Atualização da Conta (Logo após registrar o item vendido)**:
   - Assim que o item for confirmado no pedido, o banco deve descontar automaticamente aquela quantidade do estoque do produto, somar o valor daquele item (`quantidade * preço praticado`) no valor total da nota do pedido e deixar um registro no log de auditoria informando a baixa.
3. **Devolução de Mercadoria (Quando um item é removido do pedido)**:
   - Se o cliente desistir de um item e ele for excluído do pedido, o banco deve devolver automaticamente as unidades para o estoque do produto, abater esse valor do total do pedido e registrar o estorno na auditoria.

### Parte 3.3: Perfis de Acesso e Segurança da Informação
A auditoria de Segurança da Informação determinou que ninguém mais usará o usuário geral do sistema. Você deve criar 3 credenciais locais (`'localhost'`) respeitando rigorosamente o cargo de cada profissional:
1. **Administrador do Banco (`'admin_dba'@'localhost'` — senha `'Dba@Tech2026'`)**: Deve ter controle total sobre o banco `db_techmart`, podendo inclusive dar permissões para outros usuários.
2. **Gerente Comercial (`'gerente_comercial'@'localhost'` — senha `'Gerente@2026'`)**: Pode consultar todas as tabelas do banco, alterar dados na tabela de produtos e acionar a rotina de desconto por categoria e o classificador de fidelidade.
3. **Operador de Caixa (`'operador_pdv'@'localhost'` — senha `'Pdv@2026'`)**: Trabalha apenas no frente de caixa. Ele só pode visualizar produtos e clientes, e só pode visualizar e cadastrar novos pedidos e itens de pedido (jamais pode apagar registros ou alterar preços de produtos).
4. **Ajuste de Auditoria**: Após um teste, a diretoria decidiu que o `'gerente_comercial'` **não deve mais** alterar a tabela de produtos manualmente, devendo fazer reajustes apenas pela rotina automatizada. Remova a permissão de alteração direta na tabela de produtos desse gerente sem afetar os demais acessos dele.

### Parte 3.4: Plano de Contingência Contra Desastres (Backup e Recuperação)
Para finalizar sua homologação, o Diretor de Infraestrutura pediu a comprovação de que a empresa não perderá nada caso o servidor queime:
1. Realize a exportação completa do banco `db_techmart` para um arquivo externo chamado `backup_db_techmart_full.sql`, garantindo que além das tabelas e dos cadastros, todas as automações e regras de estoque criadas na Sprint 3 também estejam salvas dentro do arquivo.
2. Simule uma pane catastrófica apagando o banco `db_techmart` inteiro do servidor. Em seguida, restaure o banco a partir do arquivo de segurança gerado e comprove que os dados e as automações voltaram a funcionar perfeitamente.

---
