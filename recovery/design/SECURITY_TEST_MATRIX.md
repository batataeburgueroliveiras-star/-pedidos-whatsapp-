# Matriz de testes — isolamento multi-restaurante

**Status:** especificação de testes; nenhum teste E2E foi executado ainda.  
**Tenants:** `sushi2` e `coronel-gastrobar`.

| Área | Cenário positivo | Teste negativo obrigatório | Critério |
|---|---|---|---|
| Catálogo público | Carregar menu pelo slug de cada tenant | Alterar IDs de produto/categoria para IDs do outro tenant | Só retornar dados do tenant solicitado |
| Equipe/Auth | Admin e atendente entram no próprio tenant | Token de usuário SUSHI consulta perfil/pedido CORONEL | Bloqueio no banco, não só na UI |
| Produtos | Criar/editar produto no próprio tenant | Associar produto a categoria de outro tenant | FK/validação rejeita |
| Adicionais | Carregar grupos e adicionais válidos | Enviar adicional de outro tenant | RPC rejeita sem gravar pedido |
| Combos | Carregar composição do combo | Combinar produtos de tenants diferentes | Constraint/RPC rejeita |
| Cupons | Aplicar cupom válido do próprio tenant | Usar cupom do outro tenant | Cupom inválido para o pedido |
| Taxa de entrega | Calcular bairro/taxa por tenant | Forçar taxa de outro tenant | Valor recalculado no servidor |
| Pedido | Criar entrega/retirada e preservar snapshots | Injetar restaurante_id de outro tenant no JSON | Tenant resolvido e validado no servidor |
| Idempotência | Reenviar token do mesmo pedido | Reutilizar token em outro tenant | Sem colisão ou vazamento entre tenants |
| Rastreamento | Consultar pedido com código/token válido | Trocar slug, código ou token | Não revelar existência/dados de outro pedido |
| Status/cancelamento | Atualizar pedido como equipe autorizada | Usuário de tenant vizinho altera status | RLS/RPC nega |
| Realtime | Equipe recebe eventos do próprio tenant | Escutar canal/filtrar tenant vizinho | Nenhum evento privado cruzado |
| Pagamento checkout | Gerar cobrança sandbox do tenant correto | Usar pedido/credencial de outro tenant | Recusa antes de chamar provedor |
| Webhook | Processar evento válido uma vez | Repetir evento ou associar payment ID a outro tenant | Idempotência e vínculo validados |
| Recuperação/status | Consultar status do pagamento do pedido próprio | Solicitar status de pedido alheio | Sem leitura ou mutação cruzada |
| Histórico | Consultar pedido antigo com snapshots | Alterar catálogo e verificar pedido histórico | Nome/preço históricos preservados |
| Migração CORONEL | Importar cópia e reconciliar contagens | Forçar IDs órfãos/duplicados | Importação aborta ou registra divergência |
| PWA/cache | Alternar entre URLs dos dois tenants | Reabrir cache offline de tenant anterior | Identidade e dados não se misturam |
| Arquivos/storage | Carregar imagem do próprio tenant | Acessar caminho privado do outro tenant | Storage policy bloqueia |

## Dados sintéticos mínimos

- Dois restaurantes com UUIDs distintos.
- Um admin e um atendente por restaurante.
- Dois produtos, duas categorias, dois grupos e dois adicionais por restaurante.
- Um cupom e duas taxas por restaurante.
- Pedidos de entrega e retirada, com snapshots e pagamentos sandbox.
- Um pedido cancelado e um concluído em cada tenant.

## Evidências que devem ser anexadas à execução

- Resultado de cada teste e timestamp.
- SQLSTATE/erro esperado nos testes negativos.
- Contagens antes/depois da migração de teste.
- Soma de subtotal, desconto, taxa e total por pedido.
- Capturas de tela dos fluxos de cliente e equipe.
- Logs de checkout/webhook com dados sensíveis mascarados.
