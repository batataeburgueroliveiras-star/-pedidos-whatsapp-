# Matriz de segurança multi-restaurante — SUSHI como plataforma

**Data da inspeção:** 2026-12-09  
**Estado:** análise e desenho; nenhuma policy, grant, função ou dado foi alterado.

## 1. Estado real do banco

Os dois projetos estão ACTIVE_HEALTHY e têm RLS habilitado em todas as tabelas públicas existentes:

| Projeto | Tabelas públicas | RLS habilitado | FORCE ROW LEVEL SECURITY |
|---|---:|---:|---:|
| SUSHI | 26 | 26 | 0 |
| CORONEL | 23 | 23 | 0 |

A diferença estrutural material é que o SUSHI tem três tabelas extras de pagamento Asaas: `asaas_payment_attempts`, `asaas_webhook_events` e `asaas_webhook_settings`. O CORONEL não tem essas tabelas no schema público.

RLS não substitui GRANT. As duas camadas precisam ser revistas juntas. A inspeção encontrou GRANTs de INSERT/UPDATE para `authenticated` em algumas tabelas nas quais a policy atual só permite SELECT; a ausência de policy aplicável bloqueia a linha, mas os privilégios excessivos devem ser reduzidos para defesa em profundidade.

## 2. Matriz alvo por conjunto de tabelas

| Conjunto | Tabelas | Público sem sessão | Equipe autenticada | Escrita |
|---|---|---|---|---|
| Identidade do restaurante | restaurantes | Somente campos públicos do restaurante solicitado, via RPC pública por slug | Somente o próprio restaurante | Admin do próprio restaurante, por RPC/policy com WITH CHECK |
| Catálogo | categorias, produtos, grupos_adicionais, adicionais, cupons, taxas_entrega, combo_itens, prato_dia_dias, produto_grupos_adicionais, produto_adicionais_excluidos | Somente retorno do catálogo do slug solicitado, preferencialmente RPC agregada; sem SELECT irrestrito às tabelas-base | Somente linhas com restaurante_id = restaurante_atual() | Admin do próprio restaurante; vínculos exigem validação dos dois lados |
| Configuração operacional | configuracoes_som | Nada | Somente o próprio restaurante | Admin do próprio restaurante |
| Equipe | perfis | Nada | O próprio perfil; admin pode ler perfis do próprio restaurante | Convite/provisionamento server-side; não permitir troca de restaurante pelo cliente |
| Pedidos | pedidos | Criar somente por RPC pública que resolve tenant pelo slug e recalcula todos os valores | Admin/atendente/cozinha/entregador com recortes por função e tenant | Criar e mudar status por RPC; não conceder INSERT/UPDATE direto sem necessidade |
| Dados dos clientes | clientes | Nada | Admin/atendente do próprio restaurante; entregador só quando relacionado a entrega atribuída/liberada | Escrita por fluxo de pedido ou RPC validada |
| Filhas do pedido | itens_pedido, itens_adicionais, enderecos_entrega, entregas, historico_status, ocorrencias, pagamentos | Nada | Sempre validar restaurante do pedido pai; aplicar recorte adicional de função/entregador | RPCs específicas; WITH CHECK também precisa validar pedido pai |
| Auditoria | auditoria | Nada | Admin do próprio restaurante | Inserção por função/RPC confiável; cliente não envia restaurante arbitrário |
| Pagamento Asaas | asaas_payment_attempts, asaas_webhook_events, asaas_webhook_settings | Nada | Nenhum acesso direto por equipe, salvo leitura operacional explicitamente necessária e filtrada | Edge Function / RPC privada com service role e tenant derivado do pedido/configuração |

## 3. Evidências de risco confirmadas

### SUSHI

- Onze policies públicas incluem o slug literal `sushi2`; isso protege o único restaurante atual, mas não aceita um segundo catálogo.
- A função `criar_pedido(jsonb)` seleciona o restaurante `sushi2`; não está pronta para o CORONEL.
- A função `consultar_pedido(text,text)` valida o slug `sushi2`; precisa se tornar tenant-aware mantendo o código de rastreio vinculado ao restaurante.
- A policy `produtos_equipe` foi inspecionada com condição permissiva do tipo `ativo OR restaurante_id = restaurante_atual()`. Em uma base compartilhada isso permite leitura de produtos ativos de outros restaurantes por qualquer usuário autenticado. Deve ser substituída por escopo estrito do tenant.
- As policies públicas do catálogo ainda dão acesso direto a tabelas-base por anon. A arquitetura alvo é reduzir isso para RPC pública que devolve somente os campos necessários.
- O SUSHI mantém uma proteção adicional no fluxo de status: pedido pago online não deve avançar antes da confirmação do pagamento. Essa regra precisa ser preservada na RPC tenant-aware.

### CORONEL

As policies atuais foram projetadas para uma instalação com um único restaurante por banco. Na base compartilhada, são insuficientes:
- `produtos_publico`, `categorias_publico`, `grupos_publico` e `taxas_publico` filtram somente `ativo`.
- `cupons_publico` filtra validade/atividade, mas não restaurante.
- `restaurante_publico` usa `true`.
- `produto_adicionais_excluidos` tem policy pública `true`.
- `adicionais_publico` valida atividade/grupo ativo, mas não limita ao restaurante solicitado.
- `combo_itens_public_select`, `prato_dia_public_select` e `vinculos_publico` verificam relações internas, mas não limitam a consulta ao tenant público solicitado.
- `categorias_equipe` e `grupos_equipe` usam condição do tipo `ativo OR restaurante_id = restaurante_atual()`.
- `produtos_equipe` usa condição do tipo `ativo OR restaurante_id = restaurante_atual()`.
- Policies em endereços, itens, histórico e ocorrências verificam a existência do pedido, mas algumas não confirmam que o pedido pertence a `restaurante_atual()`.
- `pagamentos_leitura` permite leitura a partir da existência do pedido, sem comparação explícita do tenant. Isso precisa ser corrigido antes de compartilhar a base.

## 4. Regras inegociáveis para a implementação

1. O slug recebido na URL só seleciona o catálogo público. Não autentica nem autoriza funcionário.
2. O tenant administrativo é sempre obtido de `auth.uid() -> perfis.id -> perfis.restaurante_id`; o navegador não escolhe o UUID do restaurante para uma operação administrativa.
3. Todas as policies de equipe usam `restaurante_id = restaurante_atual()` ou validam o pedido pai com essa comparação explícita.
4. Toda policy de INSERT/UPDATE usa `WITH CHECK`, não apenas `USING`.
5. Tabelas filhas validam a relação com o pedido pai; tabelas de vínculos de catálogo validam os dois registros relacionados e o tenant de ambos.
6. Conceder só os privilégios necessários por role. RLS não remove GRANT.
7. Não conceder SELECT público diretamente a dados pessoais, pedidos, pagamentos, perfis, endereço, auditoria ou eventos Asaas.
8. Consultas Edge com service role devem incluir filtro explícito de restaurante/pedido; service role ignora RLS.
9. Cada função SECURITY DEFINER deve ter `search_path = ''`, nomes de objetos qualificados por schema e EXECUTE revogado de PUBLIC/roles que não precisam chamá-la.
10. Não publicar uma RPC SECURITY DEFINER no schema exposto sem revisar retorno, validações, grants e tenant derivado.
11. Realtime deve ser filtrado por restaurante, mas o filtro do canal não é uma fronteira de segurança; RLS continua obrigatório.
12. Cache e chaves localStorage/sessionStorage precisam incluir o UUID do restaurante e ser limpos ao trocar de contexto.

## 5. Funções SECURITY DEFINER — achado e tratamento

A inspeção encontrou funções SECURITY DEFINER com `search_path=public` ou `search_path=public, extensions` no SUSHI e no CORONEL. A função `process_asaas_webhook` e `concluir_primeiro_acesso` do SUSHI já aparecem com search_path vazio. Não fazer alteração em massa: cada função precisa ter o corpo revisto e referências qualificadas antes de fixar `search_path = ''`.

Funções a revisar explicitamente:
- `restaurante_atual()`
- `funcao_atual()`
- `criar_pedido(jsonb)`
- `consultar_pedido(text,text)`
- `mudar_status(uuid,status_pedido,text)`
- `admin_salvar_config(jsonb)`
- `admin_salvar_bairro(uuid,text,numeric,boolean)`
- `admin_salvar_cupons(jsonb)`
- `admin_definir_perfil_ativo(uuid,boolean)`
- `concluir_primeiro_acesso()`
- `process_asaas_webhook(...)` no SUSHI

Não conceder EXECUTE a `anon` em funções administrativas. As RPCs públicas de catálogo, criação de pedido e rastreamento devem ter contratos distintos das RPCs administrativas e retornar somente dados mínimos.

## 5A. Constraints, triggers e ações de exclusão — comparação executada

A consulta a §pg_trigger§ confirmou que SUSHI tem cinco triggers de segurança de catálogo:
- §trg_validar_combo_itens_tenant§ em §combo_itens§;
- §trg_bloquear_adicional_excluido§ em §itens_adicionais§;
- §trg_validar_prato_dia_tenant§ em §prato_dia_dias§;
- §trg_validar_exclusao_adicional_tenant§ em §produto_adicionais_excluidos§;
- §trg_validar_restaurante_produto_grupo§ em §produto_grupos_adicionais§.

No CORONEL, entre as tabelas compartilhadas inspecionadas, só foi encontrado o trigger §trg_validar_restaurante_produto_grupo§. Ao centralizar os dados, os cinco guards já existentes no SUSHI devem continuar ativos; não devem ser substituídos pelas definições do CORONEL.

A consulta a índices únicos confirmou que as tabelas operacionais compartilhadas têm índices únicos correspondentes nos dois bancos (por exemplo, telefone por restaurante, código de cupom por restaurante, token de idempotência por restaurante, pedido por pagamento, slug do restaurante e bairro por restaurante). O SUSHI também tem índices exclusivos adicionais das tabelas Asaas.

As ações de exclusão nas FKs diferem materialmente:
- SUSHI mantém em geral NO ACTION nas FKs das tabelas compartilhadas; sua exceção observada foi a FK da tabela Asaas de tentativas de pagamento para pedidos.
- CORONEL usa várias regras CASCADE, RESTRICT e SET NULL em tabelas de catálogo e de pedidos (por exemplo, filhos de pedidos, itens/adicionais, combo e prato do dia).

Portanto, não copiar FKs/ações ON DELETE do CORONEL para SUSHI automaticamente. O SUSHI é o destino e suas regras mais conservadoras devem ser preservadas; exclusão de produto/adicional com histórico deve ser decidida sem apagar snapshots de pedido.

## 5B. Funções operacionais conferidas

- §restaurante_atual()§ e §funcao_atual()§ obtêm o contexto de perfil ativo por §auth.uid()§. São SECURITY DEFINER com §search_path=public§ e precisam de revisão controlada.
- §mudar_status§ obtém perfil ativo, carrega pedido com §restaurante_id = perfil.restaurante_id§ e trava a linha com FOR UPDATE. Verifica transição permitida, atribuição de entregador, motivo de cancelamento, registra histórico/auditoria e chama o bloqueio de administração quando pagamento online ainda não foi liberado.
- §confirmar_pagamento§ obtém perfil ativo e papel permitido, confirma que o pedido é do mesmo restaurante, bloqueia confirmação manual de PIX/cartão online (que deve ser processada pelo Asaas), permite apenas formas presenciais e grava auditoria.
- Essas funções já têm verificação tenant-aware de equipe; ainda precisam de teste RLS/roles real em ambiente isolado e de ajuste do search_path antes da unificação.

## 6. Ordem de implementação

1. Preflight e inventário dos privilégios/policies.
2. Validar integridade das FKs e relações do catálogo.
3. Ajustar policies de equipe e tabela filha, incluindo o bug `ativo OR tenant`.
4. Criar RPC pública de catálogo por slug e revogar SELECT anon nas tabelas-base quando o frontend já usar a RPC.
5. Tornar criação e rastreamento de pedido tenant-aware, preservando regras de horário, preço, adicionais obrigatórios, taxas, cupom e proteção de pagamento.
6. Adaptar RPCs administrativas e provisionamento de equipe.
7. Remodelar pagamentos/webhooks por restaurante.
8. Ajustar grants, storage, Realtime e cache.
9. Rodar testes com dois usuários e dois restaurantes sintéticos.
10. Só então importar catálogo CORONEL e preparar a homologação completa.

## 7. Testes negativos obrigatórios

- usuário Gushi tenta SELECT, INSERT, UPDATE ou DELETE em linha CORONEL: zero acesso/42501;
- usuário CORONEL tenta o inverso: zero acesso/42501;
- admin tenta inserir produto com categoria de outro restaurante: rejeição;
- admin tenta associar adicional/grupo de outro restaurante: rejeição;
- entregador consulta pedido não atribuído ou de outro restaurante: zero acesso;
- usuário sem perfil ativo tenta entrar: sessão encerrada;
- visitante muda slug e tenta ler dados pessoais/pedidos: nenhum dado retornado;
- webhook de conta A tenta atualizar cobrança de tenant B: rejeição;
- evento duplicado/atrasado ou valor divergente: idempotência e reconciliação sem alterar pedido errado;
- mudança de status de pedido online pendente: rejeição;
- usuário autenticado não recebe linhas de outros tenants por policy permissiva.

## 8. Referência técnica externa

O desenho segue a separação entre GRANT e RLS, o uso de role explícita nas policies, `WITH CHECK` para gravações, a revisão de SECURITY DEFINER/`search_path` e a restrição de EXECUTE conforme a documentação atual do Supabase:
- https://supabase.com/docs/guides/database/postgres/row-level-security
- https://supabase.com/docs/guides/database/functions
- https://supabase.com/docs/guides/api/securing-your-api
