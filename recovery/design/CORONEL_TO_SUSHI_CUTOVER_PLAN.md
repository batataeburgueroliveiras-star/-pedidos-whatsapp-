# Plano de unificação SUSHI + CORONEL — corte controlado

**Estado:** preparação técnica e testes unitários; ainda não é uma migração executada.  
**Produção:** nenhum dado, usuário, policy, RPC, Edge Function, domínio ou deployment foi alterado.

## Arquitetura definida

- Um frontend comum baseado no aplicativo SUSHI/Gushi.
- SUSHI Supabase como banco central futuro.
- Cada restaurante tem UUID, slug, catálogo, taxas, equipe, pedidos e configurações separados.
- Login administrativo é por e-mail/senha; o vínculo real é `auth.uid() -> perfis.id -> perfis.restaurante_id`.
- O slug da URL seleciona catálogo público, mas não concede autorização de funcionário.
- App e banco antigos do CORONEL ficam preservados até a homologação e o corte coordenado.

## Estado verificado dos bancos

### SUSHI — `owongkojakgbvouyuzow`

- ACTIVE_HEALTHY; PostgreSQL 17.12.
- Gushi, slug `sushi2`, UUID `371cf108-b24b-4dcf-8a6a-e47d38c9b3cc`.
- 59 produtos, 16 categorias, 50 taxas, 7 pedidos.
- 1 usuário Auth, 1 perfil correspondente.

### CORONEL — `cdelqxaunnoawctkespj`

- ACTIVE_HEALTHY; PostgreSQL 17.11.
- Coronel Gastrobar, slug `coronel-gastrobar`, UUID `9b4d38f7-f6b2-4d51-adaf-61522465c15d`: 138 produtos, 19 categorias, 5 grupos de adicionais, 26 adicionais, 89 vínculos produto/grupo, 6 componentes de combos, 64 taxas, 14 pedidos, 1 perfil.
- Uma segunda linha vazia chamada Sushi usa o UUID do Gushi, sem catálogo/pedidos/perfis. Não importar.
- 2 usuários Auth, mas 1 usuário não tem perfil. Preservar e investigar essa conta; não reutilizar nem excluir automaticamente.
- 1 configuração de som e 1 MP3 de 40.085 bytes no Storage; produtos não têm imagens referenciadas.

## Pré-verificação de integridade executada

O mesmo SELECT agregado foi executado nos dois bancos para 13 verificações:
- slugs duplicados;
- produto/categoria;
- adicional/grupo;
- vínculo produto/grupo;
- componentes de combo;
- prato por dia;
- exclusão de adicional;
- item de pedido/produto;
- adicional escolhido no pedido;
- cliente/pedido;
- perfil que recebeu pagamento/pedido;
- Auth sem perfil;
- pasta Storage sem restaurante.

Resultado SUSHI: 0 divergências nos 13 itens.  
Resultado CORONEL: 0 divergências em 12 itens; 1 usuário Auth sem perfil.  
Esses SELECTs não alteraram dados.

## Compatibilidade de schema

As 12 tabelas de catálogo/configuração inspecionadas têm as mesmas colunas, tipos, nulabilidade e defaults nos dois projetos. A paridade de colunas não comprova equivalência de triggers, constraints, policies, funções e regras de pagamento; essas diferenças continuam no escopo dos testes.

## Frontend real e patch isolado

A captura do domínio de produção confirma que o HTML já lê `?restaurante=...`, busca o restaurante pelo slug e filtra as consultas de catálogo pelo UUID retornado. O login usa `signInWithPassword`, mas o `currentProfile()` original verificava só perfil ativo e não comparava `profile.restaurante_id` ao UUID selecionado; `applyRemoteProfile()` também não repetia o guard. As chaves locais de dados do cliente/pedidos lembrados/tracking eram globais.

Foi adicionado em `recovery/reconstructed/frontend/index.html` um patch isolado:
- comparação do UUID do perfil com o restaurante carregado;
- encerramento de sessão em mismatch/perfil inválido;
- segunda validação em `applyRemoteProfile()`;
- mensagem específica para login em rota errada;
- partição de LocalStorage/SessionStorage por slug.

O patch ainda não foi publicado e não substitui RLS nem RPC server-side.

## Triggers, índices e FKs — diferença real a preservar

- O SUSHI tem cinco triggers de integridade: combo tenant, bloqueio de adicional excluído, prato do dia tenant, exclusão de adicional tenant e vínculo produto/grupo tenant.
- O CORONEL tem somente o trigger de vínculo produto/grupo tenant nas tabelas compartilhadas inspecionadas.
- Os índices únicos das tabelas operacionais compartilhadas são equivalentes nos dois bancos para telefone por restaurante, combo/produto, cupom por restaurante, pagamento por pedido, referência do provedor, hash/número do pedido, token de idempotência por restaurante, usuário por restaurante, dia do prato, slug e bairro por restaurante. SUSHI tem índices exclusivos extras do Asaas.
- As ações ON DELETE são diferentes: SUSHI usa em geral NO ACTION nas FKs compartilhadas; CORONEL usa diversas CASCADE/RESTRICT/SET NULL. Preservar as regras mais conservadoras do SUSHI e não copiar ações de exclusão do CORONEL em massa.

## RPCs — achados reais

- SUSHI `criar_pedido(jsonb)` ainda seleciona exclusivamente slug `sushi2`. O cliente já envia o slug em `p->>'restaurante'`.
- O corpo existente já valida horário, modalidade, produto ativo, adicionais vinculados, obrigatoriedade, mínimos/máximos, preço, cupom, taxa, troco, idempotência e snapshots. Preservar tudo isso.
- A versão CORONEL resolve slug dinamicamente, mas não tem as proteções online do SUSHI. Adaptar a versão SUSHI, usando a resolução dinâmica, sem substituir o corpo por uma versão mais fraca.
- SUSHI `consultar_pedido` também rejeita qualquer slug diferente de `sushi2`; CORONEL resolve dinamicamente. Precisa virar tenant-aware e manter retorno mínimo.
- SUSHI tem proteção de status que impede avançar pedido online não confirmado. Preservar.
- `mudar_status` confere perfil ativo, pedido do mesmo restaurante, transição válida, atribuição de entregador, motivo de cancelamento e registra histórico/auditoria. `confirmar_pagamento` também exige pedido do mesmo restaurante e bloqueia confirmação manual de métodos online; esses guards precisam continuar tenant-aware.
- Funções SECURITY DEFINER estão com `search_path` definido como `public` ou `public, extensions` em diversos casos; revisar uma a uma, qualificar relações e reduzir EXECUTE.

## Segurança — bloqueios confirmados

- 11 policies públicas SUSHI fixam `sushi2`.
- `produtos_equipe` SUSHI permite condição do tipo `ativo OR restaurante_atual`, expondo linhas ativas de outros restaurantes a qualquer funcionário se a base for compartilhada.
- Policies públicas CORONEL incluem `true` ou apenas `ativo` sem filtro tenant em produtos, categorias, grupos, taxas, cupons, adicionais, restaurante, exclusões, combos e vínculos.
- Algumas tabelas filhas do pedido verificam existência do pedido mas não o tenant do pedido pai.
- Policies e GRANTs devem ser migrados juntos; RLS está habilitado em 26 tabelas SUSHI e 23 CORONEL, mas FORCE RLS está desligado em todas.

## Vercel

- SUSHI produção: `sushi2-pedidos-whatsapp.vercel.app`, deployment `dpl_FW8CVZZNVSPUyxAPpUepJUvcipkC`, READY.
- O branch recovery gera previews com `target:null`; a preview inspecionada servia o app offline “Bistrô Central”, herdado do main, e não o SUSHI. Não promover esses previews.
- CORONEL antigo: `pedidoscoronel.vercel.app`, projeto `prj_P29HWqagMVkbyKnedFBvXTyAhKlG`, deployment `dpl_GzGPeYzJj5gG5o4Sj2whTvnLft5v` READY. Não foi alterado.

## Importação do CORONEL planejada

- Importar apenas a linha `coronel-gastrobar` para um novo UUID de restaurante na base central.
- Remapear UUIDs/FKs de categorias, produtos, grupos, adicionais, vínculos obrigatórios/opcionais, combos, taxas, cupons e som.
- Não copiar a linha vazia `sushi2`, usuários Auth, pedidos antigos, pagamentos nem chave Pix.
- Copiar MP3 para `<novo_uuid>/som-pedidos` e atualizar config; não sobrescrever objeto do Gushi.
- Novo tenant inicia fechado e sem pagamentos online.
- Os 14 pedidos antigos permanecem no banco CORONEL até política separada de histórico/arquivo.

## Testes e artefatos já preparados

- 6 testes de contexto, 9 de autenticação e 7 de transformação do catálogo: 22 testes unitários, todos aprovados no GitHub Actions.
- 6 testes estáticos de frontend também aprovados; total CI 28/28, 0 falhas.
- Testes estáticos de fonte do frontend foram adicionados, junto com workflow GitHub Actions de somente leitura/testes, na branch recovery. A execução do workflow ainda deve ser conferida pelo status do GitHub.
- SQL read-only de preflight: `recovery/tests/TENANT_PREFLIGHT_READ_ONLY.sql`.
- Matriz de segurança: `recovery/design/MULTI_TENANT_SECURITY_POLICY_MATRIX.md`.
- Contratos de RPC: `recovery/design/PUBLIC_CATALOG_ORDER_RPC_CONTRACT.md`.
- Runbook: `recovery/design/MULTI_TENANT_EXECUTION_RUNBOOK.md`.

## Bloqueios que impedem declarar produção concluída

1. Não foi criada branch Supabase paga (custo recusado) e esta sessão não dispõe de PostgreSQL/Auth local.
2. Não foi executado teste real de RLS/Auth em ambiente isolado.
3. O HTML recuperado e o patch ainda não foram testados em navegador com Supabase de homologação.
4. RLS/GRANTs/RPCs/Edge Functions/Storage ainda precisam ser adaptados em ambiente isolado.
5. Catálogo ainda não foi importado no banco central.
6. Usuário Auth sem perfil do CORONEL ainda requer tratamento seguro.
7. Credenciais novas do administrador CORONEL precisam ser emitidas por procedimento seguro.
8. Pagamentos multi-conta ainda não foram preparados/homologados.

O corte só pode ser feito depois de E2E de dois tenants, backup e reconciliação, preservando o app/banco antigos do CORONEL durante transição.
