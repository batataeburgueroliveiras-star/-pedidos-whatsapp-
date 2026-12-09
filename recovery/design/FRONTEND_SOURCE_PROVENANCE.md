# Proveniência do código e fontes — SUSHI / CORONEL

**Inspeção:** 2026-12-09, revalidada em GitHub e Vercel.

## SUSHI

- Projeto Vercel: \`sushi2-pedidos-whatsapp\`, ID \`prj_1buTOp1D1tOQJVTGiUMuoOpgPH54\`.
- Domínio de produção: \`sushi2-pedidos-whatsapp.vercel.app\`.
- Supabase: \`owongkojakgbvouyuzow\`.
- GitHub relacionado ao projeto: \`batataeburgueroliveiras-star/-pedidos-whatsapp-\`, mas a branch \`main\` não é o código operacional do SUSHI.
- O projeto em uso foi recuperado de uma implantação Vercel como HTML/JS e 36 fragmentos estáticos. O HTML reconstituído tem 153.132 bytes e SHA-256 \`072a28163b95339257eaceadaa76dc18eedd0724b1ad4ad4c47e66fe4b1a68d7\`.
- É um snapshot de artefato publicado, não o repositório fonte original com módulos, build, testes e histórico.
- A branch \`recovery/sushi-app-snapshot-2026-12-09\` preserva os artefatos recuperados e as análises/protótipos. Deployments automáticos da branch são prévias (\`target:null\`) e não devem ser promovidos.

## Repositórios com nome semelhante

Foram consultados:
- \`batataeburgueroliveiras-star/-pedidos-whatsapp-\`
- \`batataeburgueroliveiras-star/App-whatsapp-\`

O README e o \`index.html\` na branch \`main\` de ambos descrevem/contêm um app offline de demonstração do CORONEL:
- armazenamento local no navegador;
- login de equipe de demonstração;
- dados não sincronizados com Supabase;
- 134 produtos do cardápio inicial;
- ainda cita pendências como conexão ao Supabase e sincronização entre aparelhos.

Logo, esses arquivos NÃO são o código-fonte do SUSHI multi-restaurante e não podem ser usados como base para alterar o frontend ativo do SUSHI. Também não representam o app CORONEL atual, cujo banco vivo contém 138 produtos.

## CORONEL

- Projeto Vercel antigo: \`-pedidos-whatsapp-\`, ID \`prj_P29HWqagMVkbyKnedFBvXTyAhKlG\`.
- Domínio confirmado: \`pedidoscoronel.vercel.app\`.
- Deployment READY/production verificado: \`dpl_GzGPeYzJj5gG5o4Sj2whTvnLft5v\`, com alias do domínio antigo.
- Supabase: \`cdelqxaunnoawctkespj\`.
- Nenhum domínio, alias, deployment ou dado do CORONEL foi alterado.

## Consequência de engenharia

Antes de uma integração visual, será necessário continuar a reconstrução/refatoração do HTML publicado em uma árvore fonte testável. Não assumir que o branch \`main\` do GitHub tenha o código do SUSHI. O login tenant-aware e o importador de catálogo são protótipos independentes e ainda não estão importados pelo frontend publicado.
