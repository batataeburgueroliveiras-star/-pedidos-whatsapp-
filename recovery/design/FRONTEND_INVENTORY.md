# Inventário do frontend recuperado

**Fonte:** `index.html` recomposto do deployment Vercel READY do SUSHI.  
**Integridade da fonte:** SHA-256 `072a28163b95339257eaceadaa76dc18eedd0724b1ad4ad4c47e66fe4b1a68d7`.  
**Tipo de análise:** varredura estática por padrões JavaScript; não substitui testes dinâmicos.

## Estrutura encontrada

- HTML de 153.132 bytes.
- 3 scripts inline: camada de acesso Supabase (20.553 bytes), aplicação principal (126.647 bytes) e registro do service worker (200 bytes).
- 36 fragmentos binários usados pelo service worker/PWA.
- A recuperação ainda não contém componentes-fonte separados, bundler, testes ou histórico original.

## Tabelas acessadas pelo cliente

`adicionais`, `categorias`, `clientes`, `combo_itens`, `configuracoes_som`, `cupons`, `enderecos_entrega`, `grupos_adicionais`, `historico_status`, `itens_adicionais`, `itens_pedido`, `ocorrencias`, `pagamentos`, `pedidos`, `perfis`, `prato_dia_dias`, `produto_grupos_adicionais`, `produtos`, `restaurantes`, `taxas_entrega`.

O texto `pedidos-order-sounds` também aparece no padrão estático de `.from(...)`, mas é provável que seja nome de bucket/identificador e deve ser confirmado manualmente antes de classificar como tabela.

## RPCs chamadas pelo cliente

- `admin_definir_perfil_ativo`
- `admin_definir_prioridade`
- `admin_salvar_bairro`
- `admin_salvar_config`
- `admin_salvar_cupons`
- `concluir_primeiro_acesso`
- `confirmar_pagamento`
- `consultar_pedido`
- `criar_pedido`
- `mudar_status`

Todas precisam ser classificadas por tipo de usuário, tenant, efeitos colaterais e uso de SECURITY DEFINER antes da adaptação.

## Storage e estado local

- Bucket identificado estaticamente: `pedidos-order-sounds`.
- O código contém uso de `localStorage` e `sessionStorage`; revisar chaves de cache, carrinho, configurações, sessão e tenant para evitar reaproveitamento indevido ao alternar entre estabelecimentos.
- O cliente contém listeners `postgres_changes`; os canais e filtros precisam ser auditados individualmente e protegidos por RLS.

## Pontos de refatoração obrigatórios

1. Criar um módulo único de contexto do estabelecimento, validado a partir do slug e da resposta do banco.
2. Passar o UUID do restaurante explicitamente às consultas e mutations, sem confiar no slug enviado pelo navegador.
3. Centralizar chamadas RPC em uma camada tipada e validar a autorização no servidor.
4. Isolar cache e storage por `restaurante_id`; limpar ou particionar estado ao trocar tenant.
5. Garantir que notificações, sons, histórico e subscriptions não cruzem estabelecimentos.
6. Fazer auditoria individual das dez RPCs listadas e das funções adicionais encontradas no banco.
7. Não remover nem substituir a lógica atual até passar testes de regressão do tenant SUSHI.

## Limitação

A análise é estática sobre o artefato de produção recuperado. Ela identifica chamadas literais encontradas no HTML/JS, mas não garante descobrir nomes construídos dinamicamente, chamadas indiretas ou comportamento em runtime. Nenhum código de produção foi alterado.
