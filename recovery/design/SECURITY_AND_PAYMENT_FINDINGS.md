# Auditoria complementar — segurança, pagamentos e ambiente de desenvolvimento

**Data:** 2026-12-09  
**Escopo:** SUSHI como plataforma multi-restaurante; CORONEL como segundo tenant de homologação.  
**Estado:** somente inspeção e documentação. Nenhum SQL, dado, segredo ou Edge Function de produção foi alterado.

## 1. Estado real conferido nesta etapa

- Supabase SUSHI `owongkojakgbvouyuzow`: `ACTIVE_HEALTHY`, PostgreSQL 17.12.
- Supabase CORONEL `cdelqxaunnoawctkespj`: `ACTIVE_HEALTHY`, PostgreSQL 17.11.
- Nenhum dos projetos possui branch Supabase de desenvolvimento.
- Vercel SUSHI `sushi2-pedidos-whatsapp`: implantação recuperada anterior READY e nova implantação da branch de documentação READY.
- A implantação de branch tem `target: null` e alias próprio de prévia; não substituiu o alias de produção. A geração dessa prévia ocorreu automaticamente pela integração Git–Vercel após commits nesta branch.
- GitHub `batataeburgueroliveiras-star/-pedidos-whatsapp-` está com visibilidade **public**. Não foram adicionados segredos às documentações; o código recuperado é um artefato de frontend publicado, não inclui service-role keys nem credenciais privadas.

## 2. RLS — diferença material entre os bancos

### SUSHI

As políticas públicas para `anon` estão limitadas ao slug literal `sushi2` em 11 tabelas:

- `adicionais`
- `categorias`
- `combo_itens`
- `cupons`
- `grupos_adicionais`
- `prato_dia_dias`
- `produto_adicionais_excluidos`
- `produto_grupos_adicionais`
- `produtos`
- `restaurantes`
- `taxas_entrega`

Isso protege a base atual de um único restaurante, mas não atende à seleção dinâmica de tenants. Alterar somente o frontend não altera o escopo aplicado pelo banco.

### CORONEL

As políticas foram criadas para um projeto separado, onde só há um restaurante. Ao compartilhar as mesmas tabelas entre tenants, várias políticas públicas atuais exporiam linhas de todos os estabelecimentos ativos:

- `categorias_publico` usa somente `ativo`.
- `produtos_publico` usa somente `ativo`.
- `grupos_publico` usa somente `ativo`.
- `taxas_publico` usa somente `ativo`.
- `cupons_publico` verifica atividade e validade, mas não o restaurante.
- `restaurante_publico` usa `true`, permitindo leitura de todos os registros de restaurantes.
- `produto_adicionais_excluidos` usa `true`.
- `adicionais_publico` verifica atividade/disponibilidade e grupo ativo, mas não filtra o restaurante.
- `combo_itens_public_select`, `prato_dia_public_select` e `vinculos_publico` verificam relações internas entre produto/grupo do mesmo restaurante, porém não limitam a leitura ao tenant solicitado.

**Risco confirmado:** não se pode simplesmente copiar as políticas atuais do CORONEL para um banco compartilhado.

### Pagamentos do CORONEL

A política `pagamentos_leitura` permite leitura para equipe com funções admin/atendente/entregador e verifica a existência do pedido associado, mas a expressão não inclui `p.restaurante_id = restaurante_atual()`.

Enquanto CORONEL está isolado em seu próprio projeto, essa omissão não cruza bancos. Em um banco compartilhado, poderia permitir leitura de pagamentos associados a pedidos de outro tenant. Deve ser corrigida e testada com dois usuários autenticados de restaurantes diferentes.

### Helpers de equipe

Em ambos os bancos:

- `restaurante_atual()` busca `restaurante_id` em `perfis` usando `auth.uid()` e exige `ativo`.
- `funcao_atual()` busca a função do perfil do usuário atual e também exige `ativo`.

Esses helpers são uma boa base para políticas autenticadas, mas não substituem a política explícita de cada tabela nem o controle do cliente público.

## 3. RPCs — diferenças a preservar

- SUSHI `criar_pedido(jsonb)` fixa o slug `sushi2`; CORONEL resolve o restaurante recebido no JSON.
- Ambos validam itens e calculam dados no banco, mas seus corpos não são iguais e precisam de revisão por bloco antes da unificação.
- Ambos têm `mudar_status` com validação de perfil ativo, pertencimento do pedido ao restaurante e transição permitida.
- A versão SUSHI também bloqueia transição administrativa enquanto pagamento online não tiver sido confirmado pelo Asaas. A versão CORONEL inspecionada não contém esse bloqueio.
- SUSHI tem `process_asaas_webhook`; CORONEL não tem essa RPC.
- Os helpers `restaurante_atual` e `funcao_atual` têm a mesma definição nos dois bancos.
- A migração precisa manter a proteção de pagamento online do SUSHI e incorporar os controles de tenant, sem remover regras operacionais específicas do CORONEL.

## 4. Pagamentos — implementação atual do SUSHI

O frontend recuperado chama:

- `asaas-payments` para criar PIX;
- `asaas-card-checkout` para cartão;
- `asaas-payment-status` para consultar o status;
- `asaas-payment-recover` para recuperação.

A função `asaas-webhook` recebe os eventos do provedor. Essas funções estão com validação JWT desativada no gateway e fazem validações próprias (código de acompanhamento, origem e/ou token do webhook). CORS/origem não deve ser tratado como autenticação suficiente.

Achados concretos:

1. Os endpoints usam `ASAAS_API_KEY` única e URL fixa do ambiente sandbox (`api-sandbox.asaas.com`).
2. As listas/padrões de origem aceitam domínios SUSHI, não uma configuração por tenant.
3. Operações de servidor usam a chave `service_role`, que ignora RLS. Consultas por pedido são feitas por ID, sem escopo explícito de `restaurante_id` nas queries inspecionadas.
4. `asaas-webhook` lê um único registro `asaas_webhook_settings` com `singleton=true`; não há configuração por restaurante.
5. A RPC `process_asaas_webhook` recebe evento e referência do pagamento e procura o registro por referência Asaas; não recebe tenant como argumento.
6. A tabela de eventos e a unicidade de referência do pagamento atuais foram desenhadas para o banco de um restaurante; devem ser reavaliadas para vários estabelecimentos/contas.
7. A integração atual também contém funções legadas ativas de checkout/status/recuperação. O frontend recuperado chama os endpoints listados acima; a limpeza de funções legadas só deve acontecer após localizar todos os consumidores e validar compatibilidade.

## 5. Desenho de pagamento multi-restaurante exigido

- Criar configuração por `restaurante_id`: provedor, ambiente, status da integração, identificador público/conta e referência segura ao segredo.
- Credenciais privadas ficam somente em secrets/servidor, nunca em tabela pública ou frontend.
- Para contas Asaas independentes, cada webhook deve identificar o tenant por configuração/token exclusivo e validar o payment ID na conta correspondente.
- Toda consulta com service role deve obter `restaurante_id` do pedido e confirmar que pagamento, cliente e cobrança correspondem ao mesmo tenant.
- A RPC de processamento precisa localizar e atualizar o pagamento dentro do tenant, validar provedor, método, valor e external reference, e manter idempotência.
- Evento duplicado deve ser idempotente por combinação de tenant + evento/provedor quando a configuração permitir múltiplas contas.
- Homologar PIX, cartão, estorno, evento atrasado, evento duplicado, webhook inválido, cobrança de valor diferente e pagamento após cancelamento em sandbox.
- Não configurar endpoint/conta de produção, não trocar credenciais e não ativar cobrança real durante esta fase.

## 6. Ambiente de desenvolvimento e custo

A consulta atual do Supabase retornou custo de branch de **US$ 0,01344 por hora**. Para uma branch ativa 24 horas, isso corresponde a aproximadamente US$ 0,32 por dia; em 730 horas, aproximadamente US$ 9,81. O valor real depende das horas faturadas.

- Nenhuma branch foi criada.
- É suficiente começar com uma branch de desenvolvimento SUSHI para evoluir o schema e as RPCs com fixtures sintéticas.
- Essa branch não recebe automaticamente os dados de produção; a informação do Supabase é que as migrations são aplicadas numa base nova e os dados de produção não são copiados.
- A cópia de teste do CORONEL só deve ser carregada depois do schema e do plano de mapeamento serem aprovados e dentro desse ambiente isolado.
- A criação da branch exige aprovação explícita do custo antes da execução.

## 7. Próxima sequência técnica

1. Aguardar aprovação do custo de uma branch Supabase SUSHI ($0,01344/h).
2. Criar a branch isolada; verificar estado `ACTIVE_HEALTHY`.
3. Gerar fixtures sintéticas de dois tenants, sem copiar dados reais.
4. Construir e executar primeiro as políticas RLS e constraints no ambiente isolado.
5. Criar/validar RPC pública de catálogo por slug e RPCs de pedido/rastreamento multi-tenant.
6. Adaptar chamadas do frontend e isolar cache, realtime e storage.
7. Adaptar pagamento e webhook por tenant em sandbox.
8. Carregar uma cópia de homologação dos dados CORONEL e reconciliar histórico/financeiro.
9. Rodar todos os testes de isolamento e regressão SUSHI e CORONEL.

## 8. Limites mantidos

Não foi feita qualquer alteração em tabelas, políticas, funções, credenciais, usuários, pedidos, pagamentos ou dados de produção. Nenhuma função Edge foi publicada/substituída. Nenhuma branch Supabase foi criada. Nenhum aplicativo foi removido. O app CORONEL deve continuar ativo até a homologação e autorização específica do corte.
