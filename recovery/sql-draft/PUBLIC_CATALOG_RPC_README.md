# RPC pública de catálogo por slug — draft

**Estado:** draft versionado, nunca aplicado ao Supabase real.
**Teste:** PostgreSQL vanilla 17 em serviço descartável do GitHub Actions.
**Função:** `public.public_catalog_by_slug(p_slug text) -> jsonb`.

A função retorna o shape usado pelo frontend de produção: `restaurant`, `categories`, `products`, `groups`, `adds`, `links`, `fees`, `coupons`, `comboRows`, `weekdayRows`.

As consultas:
- resolvem o slug com normalização e regex;
- retornam NULL para slug inválido/desconhecido;
- filtram cada tabela pelo UUID do restaurante resolvido;
- validam pertencimento de produto/categoria, adicional/grupo, vínculo, combo e prato por dia;
- incluem apenas registros ativos conforme o comportamento atual do frontend;
- retornam os campos públicos explicitamente selecionados, incluindo `pix_chave` usada como chave de recebimento na tela atual;
- não retornam equipe, clientes, pedidos, endereços, logs ou credenciais privadas.

A função é SECURITY DEFINER, STABLE, `search_path = ''`; todas as tabelas são schema-qualified; EXECUTE é revogado de PUBLIC e concedido a anon/authenticated.

## Arquivos

- `001_public_catalog_by_slug.sql`: função proposta.
- `catalog_rpc_fixture.sql`: schema e dois tenants sintéticos com linhas propositalmente cruzadas.
- `catalog_rpc_assertions.sql`: assertions sob role anon, slug válido/inválido, arrays e grants.
- Workflow executa isso no PostgreSQL 17 efêmero.

## Limitações

- PostgreSQL vanilla não emula Supabase Auth, PostgREST, RLS policies ou Storage.
- Esta função SECURITY DEFINER consulta dados via owner; grants para tabelas-base não são revogados neste draft.
- Não revogar SELECT anon das tabelas-base enquanto o frontend atual ainda consulta diretamente.
- O HTML de produção ainda não foi integrado com a RPC e a função não está no banco ativo.
- Antes de qualquer migração real, validar extensão, schema de roles, permissões, retorno da chave Pix pública e comportamento do PostgREST.

## Integração de frontend preparada

O HTML em \`recovery/reconstructed/frontend/index.html\` já foi alterado na branch para consumir a RPC e manter o mapeamento atual dos dados. O helper de som reutiliza o UUID já carregado e não faz uma segunda consulta direta a \`restaurantes\`. Nenhuma publicação foi feita.
