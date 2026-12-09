# Frontend recuperado com guard de tenant

Este diretório contém o HTML obtido do domínio de produção SUSHI e uma alteração
isolada para validar o restaurante associado à sessão.

- O arquivo original foi capturado via HTTP 200 de
  \`https://sushi2-pedidos-whatsapp.vercel.app\`.
- A origem de produção foi preservada; o patch só adiciona validação no cliente
  e particiona chaves locais por slug.
- O arquivo NÃO foi publicado nem promovido para o domínio de produção.
- As policies RLS e as RPCs ainda precisam de adaptação no PostgreSQL antes de
  habilitar o segundo restaurante.

Execute os testes com:

\`\`\`bash
node --test tenant-guard.test.mjs
\`\`\`

O teste cria \`vm.Script\` para fazer parse dos scripts inline sem executar o
frontend ou abrir conexão Supabase.
