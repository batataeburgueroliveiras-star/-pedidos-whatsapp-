# Patch isolado do frontend recuperado — validação de tenant

**Origem:** HTML entregue em HTTP 200 pelo domínio de produção Gushi em 2026-12-09.
**Destino:** somente esta árvore de recuperação GitHub; nunca foi implantada.
**Preservação:** o arquivo base foi capturado do frontend servido e recebeu apenas as mudanças listadas.

## Correções incluídas

1. Depois de `auth.getUser()`, a consulta ao perfil exige perfil ativo.
2. O perfil autenticado precisa ter `restaurante_id` igual ao UUID do restaurante resolvido pelo slug na rota.
3. Sessões sem perfil ativo ou de outro restaurante são encerradas; no login é mostrada mensagem específica para conta de outro restaurante.
4. `applyRemoteProfile` faz a mesma verificação antes de buscar equipe, pedidos ou iniciar subscriptions.
5. Chaves LocalStorage/SessionStorage de carrinho/local demo, dados pessoais do cliente e códigos de acompanhamento passam a incluir o slug do restaurante para separar estados entre estabelecimentos.

## O que este patch não faz

- Não altera as policies RLS, GRANTs nem RPCs no Supabase.
- Não torna `criar_pedido` ou `consultar_pedido` multi-restaurante no servidor.
- Não cria o restaurante CORONEL na base SUSHI.
- Não migra catálogo, pedidos, usuários, Storage, pagamentos ou segredos.
- Não foi testado num navegador real nem publicado.
- A segurança continua dependendo obrigatoriamente de RLS e validação server-side. O guard do frontend é uma defesa adicional.

## Validação de origem

O arquivo original em produção contém a rota `?restaurante=`, o cliente Supabase e filtros de catálogo por `restaurante.id`. O branch `main` conectado automaticamente às prévias da Vercel é outro app offline ("Bistrô Central"); não publicar nem promover os deployments de preview da branch de recuperação.


## Integração da RPC de catálogo — ainda isolada

O HTML recuperado passou a chamar \`public_catalog_by_slug(p_slug)\` uma vez no \`loadCatalog()\` e usa os arrays do retorno para manter o mapeamento de produtos, adicionais, combos e taxas já existente. O frontend valida o slug retornado e falha fechado se algum produto trouxer \`restaurante_id\` diferente do restaurante carregado.

O helper de áudio agora usa o UUID retornado por \`getRestaurantId()\` no módulo Supabase. Assim, ele não precisa consultar diretamente a tabela \`restaurantes\` por slug.

Essa integração está só na branch recovery. A RPC existe apenas como SQL draft testado em PostgreSQL descartável; ela não foi aplicada ao Supabase. As demais consultas diretas de tabelas operacionais do painel continuam sob RLS e precisam de validação real antes de revogar grants.
