# Resultado consolidado — testes de protótipos SUSHI + CORONEL

**Data:** 2026-12-09  
**Runtime:** Node.js v22.16.0  
**Ambiente:** execução local isolada em fixtures sintéticas; nenhuma chamada de escrita no Supabase.

## Resultado

- Autenticação por restaurante: 9/9 aprovados.
- Preparador de importação do cardápio: 7/7 aprovados.
- Total: 16 testes aprovados, 0 falhas.

## O que foi exercitado

- Login por e-mail/senha e normalização do e-mail.
- UID autenticado vinculado a perfil ativo.
- Correspondência de restaurante entre perfil e slug da rota.
- Bloqueio de login de um restaurante na rota do outro e regressão de Gushi.
- Encerramento de sessão em autenticação inválida ou perfil/tenant inválido.
- Remapeamento de IDs e FKs de categorias, produtos, grupos e adicionais.
- Preservação de obrigatoriedade, mínimo e máximo dos grupos de adicionais.
- Remapeamento de itens de combos, taxas e configuração de som.
- Bloqueio da linha de origem incorreta chamada Sushi, referências cruzadas e colisões/reuso de UUID.
- Mapeamento do caminho do áudio para o novo UUID do restaurante.

## O que os testes não provam

Não são testes reais do Supabase Auth, PostgreSQL/RLS, RPCs, Edge Functions, Storage, Realtime, checkout, webhook ou navegador. Não provam uma migração de dados. A integração do módulo ao frontend e a execução do importador continuam bloqueadas até existir um ambiente Postgres/Auth isolado e uma versão de frontend fonte verificável.
