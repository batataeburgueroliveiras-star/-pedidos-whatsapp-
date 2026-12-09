# Runbook de implementação e corte — SUSHI multi-restaurante

**Regra:** mudanças neste arquivo são procedimentos; nada aqui autoriza execução em produção.

## Etapa 0 — preservação e backup
- Confirmar estado ACTIVE_HEALTHY dos dois bancos.
- Gerar backup verificável antes de qualquer migração.
- Registrar IDs dos projetos, migration heads, contagens por restaurante, policies, grants, functions, triggers, constraints, Storage e usuários Auth.
- Manter o CORONEL antigo atendendo em \`pedidoscoronel.vercel.app\`.
- Bloquear alterações de catálogo enquanto se extrai snapshot de importação ou usar snapshot transacional consistente.

## Etapa 1 — ambiente isolado
- Usar ambiente PostgreSQL/Auth de homologação sem cobrança adicional ou com aprovação de custo.
- Não executar migration no SUSHI/CORONEL de produção para "testar".
- Seed com dois tenants sintéticos, dois admins, dois entregadores, pedidos, catálogo, pagamentos sintéticos.
- Aplicar migrations versionadas na ordem e testar rollback.

## Etapa 2 — hardening de schema e RLS
- Aplicar preflight read-only.
- Corrigir permissões excessivas (GRANT) e policies amplas (anon/equipe).
- Criar/revisar constraints de tenant em relações catálogo/pedido onde for seguro.
- Rever SECURITY DEFINER, search_path vazio e EXECUTE mínimo.
- Testar sem service_role e, em etapa separada, testar Edge Functions com credenciais de teste.

## Etapa 3 — RPCs e pedidos
- Criar catálogo público por slug.
- Criar pedido com tenant resolvido no servidor, preço calculado pelo servidor e idempotência.
- Fazer rastreamento limitado ao slug/código/segredo de rastreio.
- Preservar validação de horários, modalidades, mínimo, taxas, cupom, adicionais obrigatórios e proteção de pagamento online.
- Testar todas as transições permitidas e negadas de status.

## Etapa 4 — frontend
- Refatorar HTML de produção em módulos fonte recuperáveis.
- Integrar tenant context e login.
- Remover consultas públicas diretas às tabelas-base após RPCs estarem prontas.
- Adaptar cache, carrinho, sessão, Storage e Realtime por restaurante.
- Manter a aparência e as funcionalidades atuais do Gushi como regressão base.

## Etapa 5 — importação do catálogo CORONEL
- Extrair snapshot consistente do restaurante \`coronel-gastrobar\` somente; excluir a linha vazia \`sushi2\` encontrada no banco CORONEL.
- Aplicar \`menu-import.mjs\` para remapear IDs/FKs.
- Validar todas as contagens e as relações com o snapshot.
- Copiar o arquivo MP3 no bucket \`pedidos-order-sounds\` para a pasta do novo restaurante e validar hash/tamanho; atualizar \`configuracoes_som\` na mesma fase transacional da configuração.
- Não copiar chave Pix, usuário Auth, pedidos nem tentativa de pagamento no fluxo do cardápio.
- Deixar o novo restaurante fechado, sem pagamentos online, até configuração/homologação.

## Etapa 6 — equipe e acesso
- Criar/confirmar o usuário Auth do CORONEL via procedimento privilegiado seguro.
- Criar perfil vinculado ao UUID novo do restaurante.
- A proprietária define as credenciais; nunca gravar senha em Git, SQL, log ou mensagem de commit.
- Validar login, logout, reset de senha, conta desativada, tentativa de acesso cruzado, e perfil sem tenant.

## Etapa 7 — pagamentos
- Configuração por restaurante e segredo por conta.
- Adaptar todas as Edge Functions que usam service_role para exigir tenant explícito e validar relação pedido/pagamento.
- Homologar sandbox: PIX/cartão, confirmação, atraso, duplicidade, valor divergente, estorno, cancelamento, webhook não autenticado e evento de outro tenant.
- Não ativar pagamento real do CORONEL até encerramento de todos os casos.

## Etapa 8 — E2E e reconciliação
- Testar Gushi e CORONEL com usuários distintos e dois tenants.
- Reconciliar produtos, categorias, grupos, adicionais, vínculos obrigatórios/opcionais, combos, taxas e áudio.
- Garantir que os pedidos antigos CORONEL (14, conforme leitura atual) continuem consultáveis no banco antigo.
- Definir separadamente se e como histórico de pedidos será importado; nunca misturar pedidos antigos com operação ativa sem política de histórico.
- Backup final de origem/destino e registro de hashes.

## Etapa 9 — corte controlado
Pré-condições obrigatórias:
- 0 falhas de isolamento;
- 0 inconsistências de catálogo;
- regressão Gushi aprovada;
- login e permissões CORONEL aprovados;
- pagamentos sandbox aprovados ou desativados de forma explícita;
- backup de SUSHI e CORONEL concluído;
- URLs/QR codes e WhatsApp atualizados e testados.

Corte:
1. Ativar o novo tenant CORONEL fechado para testes internos.
2. Abrir operação após a validação da proprietária.
3. Promover nova implantação do SUSHI somente depois da aprovação.
4. Manter o projeto/domínio antigo CORONEL disponível em read-only/contingência pelo período de transição.
5. Não excluir banco, projeto, deployment, domínio nem histórico antigo como parte do primeiro corte.

## Bloqueios que persistem nesta execução
- Não existe Postgres/Auth local disponível nesta sessão; não há psql, postgres ou Docker.
- O Supabase development branch tem custo e foi recusado pela proprietária; nenhuma branch foi criada.
- O frontend original do SUSHI não está versionado no GitHub; temos artefato reconstruído do deployment.
- A conta CORONEL e a senha serão definidas em procedimento seguro futuro.
- O banco vivo não pode ser alterado nem migrado sem autorização expressa específica.

Portanto, o trabalho desta execução pode concluir análise, protótipos, testes unitários e documentação, mas não pode ser declarado como migração multi-restaurante pronta para produção.
