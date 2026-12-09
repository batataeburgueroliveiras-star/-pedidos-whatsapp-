# Preparador de importação de cardápio CORONEL

Este módulo produz um plano de transformação em memória. Ele NÃO abre conexão com Supabase e NÃO executa INSERT/UPDATE/DELETE.

Antes de gerar o plano, exige origem com slug exato "coronel-gastrobar", valida o restaurante de cada tabela e cria novos UUIDs. Remapeia:
- categorias e categoria_id dos produtos;
- grupos de adicionais e grupo_id dos adicionais;
- vínculos produto/grupo e flags obrigatorio, minimo e maximo;
- componentes de combos e pratos por dia;
- exclusões de adicionais;
- cupons, taxas e configurações de som.

A configuração de som recebe caminho novo sob o UUID do restaurante de destino e informa o objeto a copiar no bucket "pedidos-order-sounds". A cópia binária do Storage precisa ser realizada e validada separadamente antes de ativar o som.

A projeção do restaurante omite a chave Pix e inicia com aberto=false. A configuração do provedor de pagamento não deve ser copiada como um segredo do banco antigo.

A função não importa pedidos, equipe, pagamentos ou usuários Auth. O histórico de pedidos antigo permanece no banco CORONEL até haver plano de consulta/arquivamento separado.
