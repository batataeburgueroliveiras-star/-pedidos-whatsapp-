# Contratos de RPC — SUSHI multi-restaurante

**Estado:** contrato proposto com base nas funções e no HTML atualmente publicados. Nenhuma RPC foi criada ou alterada no banco ativo.

## 1. O que existe hoje

### Frontend

- Rota: `?restaurante=sushi2` (slug lido da URL; por padrão `sushi2`).
- `loadCatalog()` resolve slug → restaurante UUID e filtra consultas de catálogo pelo UUID.
- `currentProfile()` verifica sessão, usuário e perfil ativo, mas não compara `perfis.restaurante_id` com o UUID do restaurante carregado. Foi criado um patch isolado para cobrir essa lacuna.
- `createOrder(payload)` chama `rpc('criar_pedido', {p: payload})` e o payload já inclui o slug em `restaurante`.
- `trackOrder(code)` chama `consultar_pedido` com `p_restaurante` igual ao slug da rota.
- Painéis usam UUID do perfil para consultar pedidos e iniciar canais Realtime filtrados.

### RPC SUSHI atual

`criar_pedido(jsonb)` é SECURITY DEFINER e tem `search_path=public, extensions`. No início, fixa o restaurante:
`slug = 'sushi2' AND coalesce(p->>'restaurante','sushi2') = 'sushi2'`.

A função já faz no servidor validações que precisam ser preservadas:
- token de idempotência e código de rastreamento;
- restaurante aberto e horário da modalidade;
- nome/telefone, modalidade e quantidade de itens;
- produto ativo/disponível do restaurante;
- adicionais disponíveis e ligados ao produto;
- adicionais duplicados e regras de mínimo/máximo/obrigatoriedade do grupo;
- preço e promoção recalculados do banco;
- cupom e desconto calculados do banco;
- pedido mínimo e taxa de entrega por bairro/default;
- modalidade/forma de pagamento e troco;
- snapshots de produto/adicional no pedido;
- gravação de pedido, cliente, itens, endereço, pagamento e histórico em transação.

A versão SUSHI também permite `pix_online` e `cartao_online` e está protegida por regras adicionais que impedem avançar pedido online antes da confirmação de pagamento.

### RPC CORONEL atual

`criar_pedido(jsonb)` resolve o restaurante pelo slug recebido, com default `coronel-gastrobar`, e tem lógica parecida de validação/calculação. Contudo, não oferece os métodos online e não tem todas as proteções/constraints do SUSHI. Usar a lógica de resolução do slug como referência, mas não copiar o corpo CORONEL por cima do SUSHI.

### Rastreamento

- SUSHI `consultar_pedido(text,text)` rejeita qualquer slug diferente de `sushi2` e busca somente esse restaurante.
- CORONEL `consultar_pedido(text,text)` resolve dinamicamente `p_restaurante`.
- Ambas as funções são SECURITY DEFINER com `search_path=public, extensions`; revisar search_path, EXECUTE e dados retornados antes da adaptação.

## 2. Contrato alvo — catálogo público

Nome proposto: `public_catalog_by_slug(p_slug text)`.

- Valida slug e resolve exatamente um restaurante publicável.
- Retorna só campos que a página pública precisa.
- Filtra todas as tabelas do catálogo pelo UUID resolvido.
- Valida produtos, categorias, grupos, adicionais, combos e vínculos no mesmo tenant.
- Não retorna equipe, clientes, pedidos, endereços ou pagamentos.
- A chave Pix só pode ser incluída no retorno se for um dado de recebimento intencionalmente público e a API expuser um campo explicitamente autorizado para isso.
- Slug desconhecido/inativo não pode cair no tenant padrão.

Quando a RPC estiver homologada, remover SELECT público direto das tabelas-base que não forem mais necessárias ao cliente.

## 3. Contrato alvo — pedido público

O primeiro corte pode manter a assinatura atual `criar_pedido(jsonb)` para reduzir alterações de interface, mas o servidor precisa:
1. validar e normalizar `p->>'restaurante'`;
2. resolver o restaurante em `restaurantes`, sem aceitar UUID de tenant enviado pelo navegador;
3. bloquear slug ausente/inválido sem fallback para outra loja, exceto o comportamento legado explicitamente compatível de Gushi;
4. usar o UUID resolvido em TODAS as consultas e gravações relacionadas;
5. filtrar também os SELECTs finais que carregam produto/adicional para snapshots por restaurante;
6. preservar integralmente cálculo de preço, promoção, cupom, taxa, horário, modalidade, adicionais obrigatórios, mínimo/máximo, idempotência e payment gating do SUSHI;
7. criar cliente/pedido/itens/endereço/pagamento/histórico com tenant coerente;
8. retornar somente os campos necessários ao checkout.

A função deve impedir FK cruzada, e a validação final deve ser executada em teste PostgreSQL/Auth isolado antes de qualquer aplicação real.

## 4. Contrato alvo — rastreamento público

Manter ou evoluir `consultar_pedido(text,text)` para:
- validar slug;
- resolver restaurante por slug;
- localizar o código/hash dentro de `restaurante_id`;
- retornar status e etapas mínimas;
- evitar exposição de dados pessoais/endereço e detalhes de pagamento não essenciais;
- aplicar rate limit ou token opaco de rastreamento conforme desenho de segurança;
- rejeitar slug desconhecido sem fallback.

## 5. RPCs autenticadas e equipe

- Login: Auth valida email/senha; perfil ativo precisa ter `id=auth.uid()` e `restaurante_id` derivado do próprio perfil.
- Guard do frontend compara UUID do perfil com o restaurante selecionado na rota, mas a autorização real vem de RLS e RPC.
- `mudar_status` valida função, transição, pedido do mesmo tenant e bloqueia pedido online ainda pendente.
- Configurações, taxas e cupons só alteram `restaurante_atual()`.
- Convites continuam limitados a admin ativo do mesmo tenant.
- Provisão inicial do admin CORONEL deve ser fluxo privilegiado isolado, não convite de funcionário nem conta Auth órfã reaproveitada.

## 6. Cache, Storage e Realtime

- Cache/localStorage/sessionStorage namespaced por slug/UUID e limpo no logout/troca de contexto.
- Realtime orders/catalog com canais/filters do UUID correto; RLS continua obrigatório.
- Storage usa pasta `<restaurante_id>/...` e policy valida a sessão contra a pasta.
- Áudio do CORONEL será copiado para a nova pasta sem sobrescrever o áudio do Gushi.

## 7. Pagamentos

O SUSHI atual usa configuração Asaas singleton, origem/domínio SUSHI e Edge Functions que usam service role. Antes de habilitar pagamento CORONEL:
- configuração e segredo separados por restaurante;
- service role filtra e valida tenant explicitamente;
- webhook autentica a conta correta;
- evento idempotente por tenant + referência;
- valida valor, moeda, pedido, tenant e estado;
- sandbox cobre duplicidade, atraso, valor divergente, estorno, cancelamento e webhook de outra conta.

Não ativar cobrança real CORONEL no primeiro corte.

## 8. Critérios de aceite

- Gushi mantém login, cardápio, pedido, taxa, adicionais, combos e painel sem regressão.
- CORONEL mostra somente seu catálogo e suas taxas.
- Login cruzado encerra sessão.
- Nenhuma leitura/escrita do painel atravessa tenant.
- Criação de pedido e tracking resolvem o tenant no servidor.
- Testes RLS/Auth reais e E2E com dois tenants aprovados.
