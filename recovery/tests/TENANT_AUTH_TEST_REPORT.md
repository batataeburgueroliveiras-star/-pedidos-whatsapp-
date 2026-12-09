# Relatório de testes — autenticação por tenant

**Runtime:** Node.js v22.16.0
**Comando:** \`node --test tenant-auth.test.mjs\`
**Ambiente:** testes locais com cliente Supabase simulado; nenhuma conexão remota.

## Resultado

- 9 testes executados.
- 9 aprovados.
- 0 falhas.
- 0 ignorados.

## Casos cobertos

1. Normalização/validação do e-mail.
2. Login por e-mail/senha e confirmação do restaurante pelo perfil retornado do banco.
3. Recusa de usuário sem perfil e encerramento da sessão.
4. Recusa de perfil inativo.
5. Recusa de conta CORONEL tentando entrar na rota SUSHI.
6. Recusa quando o restaurante retornado não corresponde ao restaurante do perfil.
7. Falha de credenciais encerra sessão anterior e não consulta perfil.
8. Regressão: a conta Gushi continua válida na rota \`sushi2\`.
9. Rejeição de slug malicioso antes do login.

## Limites

Os testes comprovam apenas o comportamento do módulo com respostas simuladas. Não provam autenticação Supabase real, RLS, RPC, isolamento PostgreSQL, Realtime, Storage, pagamentos, webhook ou integração do frontend publicado. Esses testes são pré-requisitos para a homologação e ainda não foram executados.
