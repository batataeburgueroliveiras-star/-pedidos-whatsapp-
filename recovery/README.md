# Recuperação técnica do SUSHI — snapshot de implantação

Esta branch é uma área isolada de recuperação e análise. Ela NÃO é a versão final multi-restaurante e não deve ser publicada nem mesclada na branch principal.

## Origem e integridade

- Aplicação recuperada da implantação Vercel `dpl_BpiYNddBpaE7M8BHVn5rruHyTg9t` do projeto `sushi2-pedidos-whatsapp`.
- Arquivo HTML reconstruído: 153.132 bytes.
- SHA-256 do HTML: `072a28163b95339257eaceadaa76dc18eedd0724b1ad4ad4c47e66fe4b1a68d7`.
- SHA-256 do gzip original reconstruído: `5830637e3d4893448805a7d3b6c480bde69b7ea5ec29c93032e6c7989341d506`.
- Os 36 fragmentos binários originais estão arquivados como segmentos base64 em `parts/batch-*.txt`; os assets PWA originais estão em `deploy/*.b64`.
- `restore.sh` recompõe o HTML, os 36 fragmentos usados pelo service worker, o manifesto, o ícone e o service worker.
- Teste realizado no sandbox: gzip íntegro, HTML recomposto com o mesmo SHA-256, 36 fragmentos presentes, manifesto JSON válido e três scripts inline aprovados por `node --check`.

## Restaurar

Execute `bash restore.sh`. Os arquivos resultantes ficam em `build/public/`. A restauração requer Bash, Python 3, curl e gzip.

## Limitações importantes

O que foi recuperado é o artefato publicado (HTML/CSS/JavaScript embutidos), não o repositório de desenvolvimento original com componentes, histórico, testes e configuração de build. O app depende da biblioteca Supabase JS via CDN. Portanto, esta recuperação é uma base reproduzível para auditoria/refatoração, não prova de que uma nova publicação esteja pronta.

## Pendências técnicas verificadas

- A URL de entrada e o manifesto ainda usam o slug `sushi2`.
- O cliente permite ler o parâmetro `restaurante`, mas políticas RLS e RPCs no banco SUSHI ainda têm referências fixas a `sushi2`.
- `criar_pedido(jsonb)` no SUSHI valida e seleciona explicitamente o slug `sushi2`; `consultar_pedido(text,text)` também rejeita qualquer slug diferente.
- O CORONEL tem funções equivalentes com seleção dinâmica por slug, mas suas regras de pagamento diferem das do SUSHI.
- As políticas públicas do SUSHI incluem 11 referências fixas a `sushi2`.
- A reconciliação de constraints, foreign keys, pagamentos, usuários e dados do CORONEL continua pendente.

## Segurança e produção

Nenhuma migração, alteração de dados, mudança de política, publicação ou exclusão de aplicativo foi realizada. Não use esta branch em produção. Mantenha os dois aplicativos e bancos atuais até concluir testes isolados e aprovar formalmente o plano de corte.
