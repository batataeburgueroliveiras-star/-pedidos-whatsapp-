# Proveniência do código e observações do frontend — SUSHI / CORONEL

**Inspeção atualizada:** 2026-12-09  
**Estado:** somente leitura e patch em branch de recuperação; nenhum deployment foi promovido.

## SUSHI — fonte real em produção

- Vercel project: `sushi2-pedidos-whatsapp`, ID `prj_1buTOp1D1tOQJVTGiUMuoOpgPH54`.
- Domínio de produção: `https://sushi2-pedidos-whatsapp.vercel.app`.
- Supabase: `owongkojakgbvouyuzow`.
- Implantação de produção confirmada: `dpl_FW8CVZZNVSPUyxAPpUepJUvcipkC`, READY, alias do domínio SUSHI.
- O HTML real foi lido via HTTP 200. Título: `Gushi · Cardápio e Pedidos`.
- O frontend em produção é um HTML com JS/CSS embutidos, não um repositório fonte com componentes e build completos. A versão recuperada anterior tinha 153.132 bytes; a captura HTTP atual tem 153.408 caracteres no envelope de resposta.
- O HTML contém o cliente Supabase, chave publishable, funções de login, catálogo, pedidos, painel da equipe, pagamento e realtime.

## O que o frontend real já faz

1. Lê `?restaurante=...` pela URL (padrão `sushi2`).
2. Busca `restaurantes` pelo slug e guarda o UUID encontrado.
3. Carrega categorias, produtos, grupos, adicionais, vínculos, taxas, cupons, combos e dias de prato, filtrando por esse UUID.
4. O login já usa `signInWithPassword({ email, password })`.
5. `currentProfile()` busca `perfis` pelo UUID do usuário e exige perfil ativo.
6. A sessão é aplicada ao painel, a equipe/pedidos são carregados e o Realtime recebe filtros pelo UUID do restaurante.
7. A criação de pedido envia `restaurante: PedidosDB.restaurantSlug` no JSON para `criar_pedido`.
8. O rastreamento envia `p_restaurante: RESTAURANT_SLUG` para `consultar_pedido`.

## Lacunas observadas diretamente no HTML

- `currentProfile()` verifica existência e `ativo`, mas não compara `profile.restaurante_id` com o UUID do restaurante carregado pela rota. Sem essa comparação, um funcionário pode autenticar numa rota diferente da sua loja.
- `applyRemoteProfile()` não repetia uma comparação explícita entre o UUID do perfil e o UUID do catálogo antes de carregar equipe/pedidos.
- As chaves de LocalStorage/SessionStorage de dados do cliente, lista de pedidos lembrados e token de rastreamento eram globais, sem namespace do restaurante.
- O Realtime já filtra pelo UUID, mas isso não é uma fronteira de segurança; RLS no banco é obrigatório.
- O frontend consulta tabelas de catálogo diretamente; o projeto alvo é substituir leituras públicas das tabelas-base por uma RPC pública por slug depois de validar essa RPC no banco.
- A seleção de slug na URL é apenas seleção de catálogo, nunca autorização de funcionário.

## Patch isolado realizado

O arquivo `recovery/reconstructed/frontend/index.html` é uma captura do HTML servido em produção, com mudanças locais ainda não publicadas:

- perfil ativo só é aceito se `profile.restaurante_id === selectedRestaurantId`;
- em caso de perfil inexistente/inativo ou tenant diferente, a sessão é encerrada;
- a aplicação do perfil repete o guard antes de carregar pedidos/equipe;
- mensagens distinguem conta associada a outro restaurante;
- chaves de armazenamento local e tracking agora incluem o slug do restaurante.

Foram adicionados testes estáticos de fonte em `recovery/reconstructed/frontend/tenant-guard.test.mjs`; eles verificam guard, particionamento local, contrato do payload e sintaxe dos scripts inline. O workflow GitHub em `.github/workflows/recovery-tenant-guard-check.yml` executa esses testes e os 16 testes de protótipo na branch isolada. Não foi feita publicação.

## GitHub e previews — alerta de proveniência

Foram consultados os repositórios:
- `batataeburgueroliveiras-star/-pedidos-whatsapp-`
- `batataeburgueroliveiras-star/App-whatsapp-`

Os `main` encontrados nesses repositórios contêm uma versão offline de demonstração do CORONEL/Bistrô Central, com LocalStorage e login demonstrativo; não são o fonte do SUSHI em produção.

A integração automática GitHub–Vercel criou previews da branch de recuperação que servem o HTML `Bistrô Central` e não o Gushi. Essas previews têm `target:null`, não são homologação do SUSHI e não podem ser promovidas.

## CORONEL antigo

- Projeto Vercel: `-pedidos-whatsapp-`, ID `prj_P29HWqagMVkbyKnedFBvXTyAhKlG`.
- Domínio verificado: `pedidoscoronel.vercel.app`.
- Deployment de produção: `dpl_GzGPeYzJj5gG5o4Sj2whTvnLft5v`, READY, com alias do domínio.
- Supabase: `cdelqxaunnoawctkespj`.
- O projeto/domínio/deployment antigo continua sem alterações.

## Consequência técnica

O patch isolado é um avanço no guard de sessão e no particionamento local, mas não libera multi-restaurante sozinho. A correção de segurança definitiva requer policies/GRANTs/RPCs tenant-aware e testes reais de PostgreSQL/Auth. O HTML recuperado ainda precisa de integração e homologação completa antes de substituir a produção.
