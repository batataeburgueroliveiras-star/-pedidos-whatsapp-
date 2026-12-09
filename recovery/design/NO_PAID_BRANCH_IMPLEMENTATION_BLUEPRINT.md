# Blueprint de implementação sem branch Supabase paga

**Estado:** proposta de código e SQL para revisão; não aplicada.  
**Restrição respeitada:** nenhuma branch Supabase foi criada e nenhum banco ativo foi alterado.

## Como continuaremos sem branch de banco

1. Usar GitHub como ambiente de versionamento isolado: todo código, testes e SQL ficam na branch `recovery/sushi-app-snapshot-2026-12-09`.
2. Usar a prévia automática da Vercel apenas para validar que a documentação/artefatos de recuperação continuam compiláveis como site estático. Não conectar essa prévia a dados reais adicionais nem tratá-la como homologação funcional.
3. Escrever migrações como arquivos SQL versionados e revisáveis. Não executar contra SUSHI ou CORONEL.
4. Construir fixtures e testes automatizados locais, sem credenciais e sem dados reais.
5. Quando a etapa exigir PostgreSQL real com RLS e Auth, parar antes de qualquer execução e decidir uma alternativa gratuita/sem custo adicional (por exemplo, PostgreSQL local efêmero) ou pedir autorização para outro ambiente. Não usar os bancos de produção como substituto.

## Observações do schema SUSHI confirmadas por leitura

- `restaurantes` contém `id`, `nome`, `slug`, horários, telefone/WhatsApp, chave Pix, tempo de preparo, pedido mínimo, taxa padrão e estado aberto.
- `perfis` contém `id`, `restaurante_id`, `nome`, `usuario`, `funcao`, `ativo`.
- `produtos`, `categorias`, `grupos_adicionais`, `adicionais`, `cupons`, `taxas_entrega`, `combo_itens`, `prato_dia_dias` e `produto_grupos_adicionais` carregam `restaurante_id`.
- `pedidos` carrega `restaurante_id`; `itens_pedido`, `itens_adicionais`, `enderecos_entrega`, `entregas`, `historico_status`, `ocorrencias` e `pagamentos` dependem do pedido por FK e precisam de políticas via relacionamento com `pedidos`.
- `produto_adicionais_excluidos` tem `produto_id` e `adicional_id`, mas não `restaurante_id`; deve validar ambos os lados pela relação.
- `configuracoes_som` usa `restaurante_id`.
- Tabelas Asaas incluem `asaas_payment_attempts`, `asaas_webhook_events` e `asaas_webhook_settings`; sua chave/escopo atual pressupõe uma integração singleton e não é adequada sem remodelagem.

## Estratégia de RLS

### Funções de contexto

Reutilizar os helpers existentes `restaurante_atual()` e `funcao_atual()` para operações autenticadas, depois de revisar grants e `search_path`. Não substituir as definições sem preservar comportamento e privilégios.

Para leitura pública, não usar `auth.uid()` nem conceder acesso a todos os restaurantes. A aplicação deverá chamar RPC pública limitada ao slug, que devolve apenas os campos públicos do restaurante e catálogo correspondente. O slug seleciona o catálogo; não autoriza operações administrativas.

### Tabelas com restaurante_id direto

- Catálogo: categorias, produtos, grupos_adicionais, adicionais, cupons, taxas_entrega, combo_itens, prato_dia_dias, produto_grupos_adicionais, configuracoes_som.
- Equipe: perfis.
- Operação: pedidos e auditoria.

Para cada tabela, separar SELECT público de SELECT/INSERT/UPDATE/DELETE autenticado. Policies de equipe devem verificar `restaurante_id = restaurante_atual()` e perfil ativo. Policies de escrita devem aplicar a mesma condição em `WITH CHECK`, não apenas em `USING`.

### Tabelas dependentes de pedido

Pagamentos, itens, endereço, entrega, histórico e ocorrências devem conferir que o pedido relacionado pertence a `restaurante_atual()`. A existência do pedido, sozinha, não basta: a condição precisa comparar explicitamente o restaurante do pedido com o tenant do usuário.

### Relacionamentos cruzados

Criar/validar FKs compostas com `restaurante_id` para impedir produto/categoria/grupo/adicional de tenants diferentes. Onde a tabela de junção não possui `restaurante_id`, adicionar coluna derivada e constraint apenas após uma migração de preenchimento auditada; alternativa é FK composta usando tenant nas duas relações e trigger de integridade, avaliada com cuidado.

## Sequência de arquivos SQL quando houver PostgreSQL de teste

1. `001_preflight_schema.sql`: extensão, enums, constraints e funções existentes.
2. `002_tenant_integrity.sql`: constraints compostas e verificação de vínculos.
3. `003_auth_helpers.sql`: funções de tenant e grants mínimos.
4. `004_rls_catalog.sql`: policies públicas via RPC e equipe por tenant.
5. `005_rls_orders.sql`: pedidos e tabelas filhas.
6. `006_rpc_orders.sql`: criar_pedido, consultar_pedido, mudar_status, cancelamento e idempotência.
7. `007_payment_tenant_model.sql`: configuração por restaurante, eventos idempotentes e tentativas de cobrança.
8. `008_grants_storage_realtime.sql`: grants, storage e realtime.
9. `009_seed_synthetic.sql`: dois restaurantes sintéticos, usuários sintéticos e catálogo fictício.
10. `010_assertions.sql`: testes positivos e negativos de isolamento.

## Regras para testes locais

- Nunca usar chaves, tokens, e-mails, telefones ou pedidos reais.
- Fixtures devem usar nomes claramente artificiais (Tenant Alfa/Beta).
- Testar com duas identidades autenticadas distintas; service_role não é válida para provar RLS.
- Verificar leitura, inserção, atualização, exclusão, RPC, realtime, storage e tracking cruzado.
- Os testes negativos devem falhar de forma segura, sem revelar se o registro de outro tenant existe.
- Cada migration deve ter um preflight, pós-condições e plano de rollback.
- Não gerar SQL de rollback que apague dados de pedidos ou pagamentos.

## Limitação atual

Sem PostgreSQL isolado, podemos preparar e revisar o código, gerar fixtures, fazer análise estática e testar o frontend. Não podemos afirmar que RLS, grants, SECURITY DEFINER, Auth, Realtime ou triggers funcionam corretamente em runtime. A homologação desses itens fica bloqueada até existir um PostgreSQL efêmero/isolado.
