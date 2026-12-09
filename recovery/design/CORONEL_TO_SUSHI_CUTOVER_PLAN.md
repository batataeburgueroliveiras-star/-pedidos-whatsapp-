# Plano de unificação SUSHI + CORONEL — corte controlado

**Estado:** desenho e validações de cliente; não é uma migração executada.
**Ambiente:** somente branch de recuperação GitHub e testes Node isolados.
**Produção:** nenhum banco, usuário, política, Edge Function, pedido, pagamento ou deployment foi alterado.

## Decisão de arquitetura

- Manter o aplicativo SUSHI como único frontend.
- Manter o Supabase SUSHI como banco central da operação.
- O acesso administrativo será por e-mail e senha aleatórios definidos pela proprietária.
- O vínculo autoritativo será `auth.uid() = perfis.id` e `perfis.restaurante_id`.
- O slug na URL seleciona a tela/catálogo, mas nunca concede permissão.
- SUSHI/Gushi e CORONEL terão perfis, produtos, categorias, adicionais, combos, cupons, taxas e pedidos isolados por `restaurante_id`.
- O banco e o app antigos do CORONEL ficam preservados até a homologação e o corte formal.

## Estado real consultado

### Supabase SUSHI — projeto `owongkojakgbvouyuzow`

- Estado: ACTIVE_HEALTHY; PostgreSQL 17.12.
- 1 restaurante: Gushi, slug `sushi2`, ID `371cf108-b24b-4dcf-8a6a-e47d38c9b3cc`.
- 59 produtos, 16 categorias, 50 taxas de entrega, 7 pedidos.
- 1 perfil e 1 usuário Auth; o usuário existente possui perfil.
- As políticas RLS públicas atuais usam o slug literal `sushi2` em 11 tabelas.
- RPC `criar_pedido(jsonb)` e `consultar_pedido(text,text)` continuam restritas ao SUSHI.

### Supabase CORONEL — projeto `cdelqxaunnoawctkespj`

- Estado: ACTIVE_HEALTHY; PostgreSQL 17.11.
- 2 linhas em `restaurantes`:
  - Coronel Gastrobar, slug `coronel-gastrobar`, ID `9b4d38f7-f6b2-4d51-adaf-61522465c15d`: 138 produtos, 19 categorias, 64 taxas, 14 pedidos e 1 perfil.
  - Sushi, slug `sushi2`, ID `371cf108-b24b-4dcf-8a6a-e47d38c9b3cc`: nenhum produto, categoria, taxa, pedido ou perfil.
- No CORONEL, há também 5 grupos de adicionais, 26 adicionais, 89 vínculos produto/grupo, 6 itens de combos, 1 configuração de som, 0 cupons, 0 pratos por dia e 0 exclusões de adicionais.
- 2 usuários Auth no projeto, mas somente 1 deles tem perfil vinculado. Não reaproveitar contas antigas automaticamente.
- A segunda linha chamada Sushi reaproveita o UUID real do Gushi. Não importar essa linha para o SUSHI nem tratá-la como fonte de catálogo do CORONEL.
- As policies públicas foram feitas para banco isolado e algumas não filtram restaurante_id. Não copiá-las para uma base compartilhada.

### Compatibilidade estrutural do catálogo

A comparação de `information_schema.columns` nos dois projetos confirmou o mesmo conjunto de colunas, tipos, nulabilidade e defaults nas 12 tabelas relevantes inspecionadas: `restaurantes`, `categorias`, `produtos`, `grupos_adicionais`, `adicionais`, `produto_grupos_adicionais`, `produto_adicionais_excluidos`, `combo_itens`, `prato_dia_dias`, `cupons`, `taxas_entrega` e `configuracoes_som`. Isso permite preparar o mesmo mapeamento lógico, mas não elimina a necessidade de testar constraints, triggers, RLS, RPCs e regras de negócio do banco de destino.

### Autenticação identificada no frontend recuperado

O código já usa `signInWithPassword({ email, password })`, busca `perfis` pelo ID do usuário autenticado e rejeita perfis ausentes/inativos. O fluxo recuperado ainda não compara o tenant do perfil com o slug solicitado na URL; isso foi acrescentado como protótipo em `tenant-auth.mjs`, com testes unitários.

A função Edge `admin-convidar-funcionario` existente só permite que um administrador ativo convide atendente/cozinha/entregador para o próprio restaurante. Ela não é um fluxo seguro para provisionar o administrador inicial de outro tenant.


### Vercel — aplicativo SUSHI atual

- Projeto: `sushi2-pedidos-whatsapp`, ID `prj_1buTOp1D1tOQJVTGiUMuoOpgPH54`.
- Domínio verificado: `sushi2-pedidos-whatsapp.vercel.app`.
- Implantação de produção observada: `dpl_FW8CVZZNVSPUyxAPpUepJUvcipkC`, estado READY, com alias do domínio SUSHI.
- A implantação mais recente da branch de recuperação continua sendo prévia (`target:null)); não foi promovida para produção.

### Vercel — aplicativo SUSHI atual

- Projeto: `sushi2-pedidos-whatsapp`, ID `prj_1buTOp1D1tOQJVTGiUMuoOpgPH54`.
- Domínio de produção verificado: `sushi2-pedidos-whatsapp.vercel.app`.
- Implantação de produção observada: `dpl_FW8CVZZNVSPUyxAPpUepJUvcipkC`, estado READY, com alias do domínio SUSHI.
- A implantação mais recente da branch de recuperação continua sendo prévia (`target:null`); não foi promovida para produção.

### Vercel — aplicativo antigo do CORONEL

- Projeto: `-pedidos-whatsapp-`, ID `prj_P29HWqagMVkbyKnedFBvXTyAhKlG`.
- Domínio de produção verificado: `pedidoscoronel.vercel.app` (verificado e associado a esse projeto).
- Implantação de produção observada: `dpl_GzGPeYzJj5gG5o4Sj2whTvnLft5v`, estado READY, com alias `pedidoscoronel.vercel.app`.
- O projeto também tem prévias READY com `target:null`; não confundir essas prévias com a produção.
- Nenhum alias, domínio, deployment ou projeto Vercel do CORONEL foi modificado. A URL antiga deve continuar servindo o sistema antigo até a homologação completa do SUSHI multi-restaurante e o corte coordenado.

## Escopo da importação do CORONEL

Importar para o restaurante CORONEL criado na base SUSHI, com remapeamento seguro de IDs e FKs:
- restaurante e configurações públicas necessárias;
- categorias e produtos;
- grupos de adicionais e adicionais;
- vínculos produto/grupo e exclusões de adicionais;
- itens de combos e pratos por dia;
- cupons;
- taxas de entrega;
- configurações de som, se o asset correspondente for mantido.

Não importar a linha vazia Sushi do banco CORONEL. Não sobrescrever produtos, categorias, taxas, configurações ou dados operacionais do Gushi. Preservar o banco antigo do CORONEL como arquivo de histórico. Os 14 pedidos existentes não devem ser recriados como pedidos ativos na nova operação sem uma decisão específica de migração histórica; devem permanecer consultáveis no banco antigo até a política de arquivamento ser definida.

A importação deve usar IDs novos ou um mapeamento determinístico por tabela; jamais confiar que UUIDs aleatórios não colidirão. Todas as FKs e tabelas dependentes precisam ser remapeadas dentro da mesma transação.

### Storage e imagens do CORONEL

- Os 138 produtos do CORONEL têm `imagem_path` vazio (nenhuma imagem referenciada).
- O bucket `pedidos-order-sounds` existe nos dois projetos, é público e aceita áudio. No banco CORONEL foi encontrado 1 objeto MP3 de 40.085 bytes.
- A configuração de som usa o caminho `9b4d38f7-f6b2-4d51-adaf-61522465c15d/som-pedidos`.
- Na importação, o arquivo deverá ser copiado para `<NOVO_UUID_CORONEL>/som-pedidos` no bucket do SUSHI, e `configuracoes_som.arquivo_path` deverá apontar para o caminho novo. O bucket de destino já possui 1 objeto do Gushi; ele não deve ser sobrescrito.
- O protótipo de importação gera esse mapeamento de Storage, mas não executa a cópia binária.

### Storage e imagens do CORONEL

- Os 138 produtos do CORONEL têm `imagem_path` vazio (nenhuma imagem referenciada).
- O bucket `pedidos-order-sounds` existe nos dois projetos, é público e aceita áudio. No banco CORONEL há 1 objeto MP3 de 40.085 bytes.
- A configuração de som usa o caminho `9b4d38f7-f6b2-4d51-adaf-61522465c15d/som-pedidos`.
- Na importação, o arquivo precisará ser copiado para `<NOVO_UUID_CORONEL>/som-pedidos` no bucket do SUSHI e `configuracoes_som.arquivo_path` atualizado. O bucket de destino já contém 1 objeto do Gushi, que não pode ser sobrescrito.
- O preparador de importação já produz esse mapeamento, mas não executa a cópia binária.

## Requisitos obrigatórios antes de autenticação compartilhada

1. Substituir as 11 policies públicas fixadas em `sushi2` por leitura pública por slug, preferencialmente via RPC de catálogo com retorno restrito a campos públicos.
2. Corrigir também a policy atual `produtos_equipe`, que permite leitura de produtos ativos sem restringir o restaurante; todas as policies autenticadas devem exigir `restaurante_id = restaurante_atual()` e INSERT/UPDATE devem usar `WITH CHECK`.
3. Todas as tabelas filhas de pedidos devem validar o restaurante do pedido pai.
4. Validar relações categoria/produto/grupo/adicional/combo para impedir FKs cruzadas entre tenants.
5. Ajustar RPCs de pedido para receber o contexto de catálogo e resolver o restaurante no servidor, sem aceitar UUID arbitrário do navegador.
6. Preservar a proteção do SUSHI que impede avançar pedido online antes da confirmação de pagamento.
7. Corrigir pagamentos/Asaas: atualmente há chave e webhook singleton, domínios SUSHI e consultas service-role por ID sem filtro explícito de tenant. Não ativar pagamentos do CORONEL até implementar configuração por restaurante, escopo explícito e idempotência.
8. Isolar cache, localStorage, Realtime channels e Storage por restaurante.
9. Fazer provisão do novo admin em operação privilegiada controlada, vinculando o UUID Auth ao perfil correto. Nenhuma senha deve ser gravada em arquivo, SQL versionado, frontend ou log.

## Sequência de homologação e corte

1. Preparar schema e migrações tenant-aware em PostgreSQL/Auth isolado.
2. Rodar testes RLS negativos entre dois usuários sintéticos e dois restaurantes sintéticos.
3. Executar regressões de pedidos, transições, impressão/alertas, cupons e taxas para o Gushi.
4. Importar catálogo CORONEL em base de homologação e reconciliar contagens/relacionamentos.
5. Criar a conta CORONEL com o e-mail e senha definidos pela proprietária; testar login, logout, troca de rota e isolamento.
6. Homologar criação/rastreamento/cancelamento de pedido, taxas, adicionais obrigatórios/opcionais, combos, retirada/entrega e permissões.
7. Homologar cobrança sandbox separada por restaurante, duplicidade/atraso de webhook, valor divergente e pagamento após cancelamento.
8. Fazer backup verificável de ambos os projetos e registrar checksums/contagens.
9. Somente após aprovação final, promover o novo frontend e aposentar o frontend antigo do CORONEL. Não excluir o banco antigo nem os pedidos históricos.

## Protótipos e testes adicionados nesta etapa

- `recovery/prototype/tenant-auth.mjs`: login por e-mail/senha, confirmação do UID, perfil ativo e correspondência do slug com o restaurante vinculado ao perfil.
- `recovery/prototype/menu-import.mjs`: plano de remapeamento de UUIDs/FKs de categorias, produtos, grupos, adicionais, combos, pratos por dia, vínculos obrigatórios/opcionais, taxas, cupons e som.
- A importação bloqueia a linha errada `Sushi`, recusa referências cruzadas, não copia a chave Pix e mantém o novo restaurante inicialmente fechado.
- Foram escritos 9 testes de autenticação e 7 de transformação de cardápio; todos passam em Node.js local (16/16). São testes unitários com fixtures/clientes simulados, não testes de banco real nem E2E.

## Protótipos e testes adicionados nesta etapa

- `recovery/prototype/tenant-auth.mjs`: fluxo por e-mail/senha, verificação do UID, perfil ativo e correspondência do slug com o restaurante vinculado ao perfil.
- `recovery/prototype/menu-import.mjs`: transforma o catálogo com novos UUIDs/FKs para restaurante, categorias, produtos, grupos, adicionais, vínculos obrigatórios/opcionais, combos, taxas, cupons e configuração de som.
- O importador bloqueia a linha errada `Sushi`, rejeita dados de outro restaurante, não reutiliza UUIDs da origem, não copia a chave Pix e inicia o novo restaurante fechado.
- Foram escritos 9 testes de autenticação e 7 de transformação do cardápio. Os 16 testes unitários passam em Node.js local com fixtures/clientes simulados; não são testes de banco real nem E2E.

## Bloqueios atuais

- Não foi criada branch Supabase paga; a proprietária recusou o custo por hora.
- Não foi executada migration nem teste RLS real num Postgres/Auth isolado; este ambiente não dispõe de PostgreSQL local/Docker e a branch Supabase paga foi recusada.
- O frontend publicado é um artefato HTML/JS recuperado, não o projeto-fonte original com módulos e pipeline. O módulo de login e o preparador do cardápio ainda não foram ligados ao frontend nem a uma transação real.
- A conta CORONEL ainda não pode ser provisionada: as credenciais serão definidas pela proprietária e não devem ser inventadas ou registradas neste repositório.
- O CORONEL antigo continua em produção em `pedidoscoronel.vercel.app`; não foi alterado. Não existe evidência suficiente para desativar esse app ou alterar aliases/deployments.

Por esses motivos, o protótipo de login e seus testes são progresso real, mas não representam autenticação multi-restaurante em produção nem conclusão do corte.
