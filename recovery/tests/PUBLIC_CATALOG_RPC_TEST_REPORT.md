# Testes da RPC de catálogo — PostgreSQL 17 descartável

**Ambiente:** serviço PostgreSQL 17 em GitHub Actions, com schema e dados sintéticos.
**Nenhum Supabase ativo foi conectado.**

Os assertions cobrem:
1. Lookup CORONEL com slug em maiúsculas e espaços.
2. Retorno de dados públicos esperados no shape do frontend.
3. Filtro por tenant de produtos/categorias, grupos, adicionais, vínculos, taxas, cupons, combos e dias.
4. Rejeição de relações cruzadas propositais entre dois tenants.
5. Consulta Gushi independente.
6. Slug inexistente e slug com path traversal retornam NULL.
7. EXECUTE concedido a anon/authenticated e removido de PUBLIC.

O teste é uma validação de SQL no PostgreSQL 17; não é uma homologação Supabase completa e não altera os bancos reais.
