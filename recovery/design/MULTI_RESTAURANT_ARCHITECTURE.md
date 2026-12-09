# Projeto de evolução — SUSHI como plataforma multi-restaurante

**Status:** desenho técnico em desenvolvimento; não aprovado para execução em produção.  
**Baseline:** branch de recuperação `recovery/sushi-app-snapshot-2026-12-09`.  
**Inspeção atualizada:** 2026-12-09.

## Objetivo funcional

Evoluir o app SUSHI para suportar estabelecimentos independentes dentro da mesma aplicação, sem misturar catálogo, equipe, pedidos, taxas, configurações ou recebimentos. O primeiro estabelecimento continua sendo Gushi/SUSHI; CORONEL será o segundo tenant de validação. O painel ARVYON permanece fora deste escopo.

## Evidências atuais

- Os projetos Supabase SUSHI (`owongkojakgbvouyuzow`) e CORONEL (`cdelqxaunnoawctkespj`) estão `ACTIVE_HEALTHY`.
- Nenhum dos dois projetos possui branch de desenvolvimento Supabase neste momento.
- O schema SUSHI já tem `restaurantes` e `perfis(restaurante_id)`; as tabelas operacionais usam `restaurante_id` em sua maioria.
- A aplicação recuperada usa `?restaurante=sushi2`, mas a camada de dados ainda não é multi-tenant: RPCs e 11 políticas RLS contêm o slug fixo `sushi2`.
- O SUSHI e o CORONEL têm diferenças de constraints, ações FK, autenticação e pagamentos. Portanto, não é seguro importar dados ou substituir funções por cópia direta.

## Modelo de isolamento proposto

1. **Identidade do tenant:** cada estabelecimento tem UUID e slug únicos na tabela `restaurantes`. O slug é identificador público, não prova de autorização.
2. **Equipe:** `perfis.id = auth.uid()`, `perfis.restaurante_id` define o tenant e `ativo = true` é obrigatório. Toda leitura e escrita administrativa deve conferir esse vínculo no banco.
3. **Cliente público:** catálogo público deve ser obtido por operações explicitamente escopadas ao slug/UUID. Não conceder à role `anon` acesso irrestrito às tabelas operacionais. Se a consulta direta atual não conseguir impor tenant de forma confiável, migrar catálogo para RPC pública limitada ao slug.
4. **Pedidos:** criação recebe slug como dado de entrada, resolve o UUID no banco e valida todos os IDs de produto, categoria, adicional, grupo, cupom e taxa contra o mesmo `restaurante_id`. Valores e nomes são recalculados no servidor; snapshots históricos permanecem.
5. **Rastreamento:** código/token do pedido deve localizar o pedido somente dentro do tenant indicado, com validação de hash/token e resposta mínima.
6. **Realtime:** filtros do cliente melhoram eficiência, mas RLS continua sendo a barreira real. Eventos de pedidos só podem ser vistos por equipe ativa do tenant dono.
7. **Pagamentos:** configuração por restaurante, ambiente (sandbox/produção), credencial armazenada como secret e webhook com identificação/validação inequívoca do tenant. Toda operação com service role deve confirmar o vínculo pedido ↔ restaurante antes de ler ou gravar.
8. **Auth:** usuários CORONEL não são automaticamente usuários SUSHI. Criar fluxo de convite/recuperação de acesso; nunca copiar hashes de senha ou presumir IDs iguais.

## Sequência de implementação em ambiente isolado

### Fase A — preparar desenvolvimento
- Obter ambiente de desenvolvimento sem tocar nos dois bancos ativos.
- Se o provisionamento de branch Supabase gerar custo, interromper e apresentar o valor antes de criar.
- Guardar baseline recuperada sem alterações; refatorar em branch de trabalho separada.
- Separar o HTML monolítico em módulos com testes de regressão, preservando a experiência atual do SUSHI.

### Fase B — banco e segurança
- Inventariar todas as tabelas, policies, grants, views, triggers, funções, enums e constraints dos dois projetos.
- Criar helpers de autorização com `SECURITY DEFINER` cuidadosamente limitados e `search_path` fixo, evitando recursão em RLS.
- Trocar políticas com slug hardcoded por autorização baseada em `restaurante_id` e perfil ativo.
- Restringir leitura pública; não usar filtro JavaScript ou parâmetro de URL como mecanismo de segurança.
- Unificar RPCs preservando as diferenças de métodos de pagamento e validações.
- Adicionar constraints compostas/FKs quando necessário para impedir vínculos entre tenants diferentes.

### Fase C — aplicação
- Resolver tenant pela URL/rota e carregar identidade do restaurante no servidor.
- Tornar logo, cores, nome, telefone, horários, catálogo, adicionais, taxas e opções de pagamento configuráveis por tenant.
- Escopar cada query, mutation, subscription, cache local, storage path e exportação.
- Remover dependência de slug padrão fixo, mantendo redirecionamento/compatibilidade para o link SUSHI existente.

### Fase D — pagamentos
- Modelar configuração Asaas por restaurante e ambiente, sem segredo no frontend.
- Validar assinatura/token do webhook por tenant e registrar evento com idempotência.
- Garantir que checkout, status e recuperação validem pedido, tenant, valor e provedor.
- Não habilitar produção financeira até homologar sandbox para os dois estabelecimentos.

### Fase E — migração de teste CORONEL
- Fazer cópia de homologação, nunca exportação/importação diretamente na produção.
- Preservar IDs quando possível; mapear IDs quando necessário com tabela de correspondência.
- Migrar categorias, produtos, grupos/adicionais, vínculos, cupons, taxas, clientes, pedidos, itens, endereços, pagamentos, histórico, entregas, auditoria e configurações.
- Preservar snapshots, números de pedido, timestamps, status, valores, cancelamentos e referências de pagamento.
- Reconciliar contagens, somatórios, órfãos, duplicidades e constraints antes de liberar testes.

### Fase F — validação e corte
- Rodar matriz de testes de isolamento e fluxo ponta a ponta.
- Aprovação explícita da proprietária para qualquer migração real, publicação, troca de domínio/links ou aposentadoria do app CORONEL.
- Manter os dois apps originais ativos até o novo fluxo estar validado e o plano de reversão testado.

## Critérios de aceite

- Dois tenants conseguem operar simultaneamente sem compartilhar dados privados.
- Usuário de um restaurante não consegue consultar, alterar, cancelar ou receber eventos do outro, mesmo alterando IDs manualmente.
- Cliente público só consegue criar e rastrear pedidos dentro do tenant informado e com token válido.
- Catálogo, taxas, cupons, adicionais, combos, permissões, relatórios e pagamentos são independentes.
- Todos os pedidos históricos do CORONEL e seus registros financeiros ficam reconciliados.
- O SUSHI atual continua funcional e não perde suas capacidades de pagamento.
- Build, testes automatizados, E2E e PWA offline passam em homologação.

## Bloqueios atuais

- Não existe branch Supabase de desenvolvimento em nenhum dos dois projetos. O provisionamento exige verificação de custo.
- A recuperação é artefato de implantação (HTML/CSS/JS embutidos), não o repositório-fonte original.
- Ainda falta gerar fixtures sintéticas e implementar/testar as políticas e RPCs em ambiente isolado.
- Nenhuma alteração de banco, dado, segredo, deployment ou app de produção foi feita nesta etapa.
