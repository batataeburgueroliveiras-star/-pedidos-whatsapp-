# Relatório de testes locais — protótipo de contexto de tenant

**Data:** 2026-12-09  
**Commit testado:** `64facf4c45599b5661b41a84d2b6ec855a31d6a3`  
**Runtime:** Node.js v24.23.0  
**Comando:** `node --test tenant-context.test.mjs`

## Resultado

- Testes: 6
- Aprovados: 6
- Falhas: 0
- Ignorados: 0
- Duração reportada: 71,170243 ms

## Casos executados

1. Normalização de slug válido.
2. Rejeição de slug malformado, path traversal, espaços internos, null e número.
3. Validação do UUID, nome e congelamento do registro de tenant.
4. Particionamento do cache por UUID de restaurante.
5. Bloqueio fail-closed de resposta pertencente a outro tenant.
6. Leitura do slug pela URL sem inferir autorização.

## O que este resultado prova

O módulo puro de contexto de tenant passa nos seis testes unitários definidos. O código não contém conexão com Supabase e não executa operações remotas.

## O que este resultado NÃO prova

- Não comprova isolamento real no PostgreSQL/RLS.
- Não comprova segurança das RPCs ou Edge Functions.
- Não comprova comportamento de Auth, Realtime, Storage, checkout ou webhook.
- Não comprova integração do protótipo com o frontend recuperado.
- Não é teste E2E nem homologação dos dois restaurantes.

Esses testes continuam bloqueados até haver um PostgreSQL/Auth isolado e fixtures sintéticas. Nenhum banco, dado ou deployment de produção foi alterado.
