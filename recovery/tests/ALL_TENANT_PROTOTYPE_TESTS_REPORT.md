# Resultado consolidado — testes multi-restaurante SUSHI + CORONEL

**Execução GitHub Actions:** run 48312810196 (conclusão success).  
**Commit auditado:** \`cc8e612cb8b983f9c7d4bc4d8cf5c49c8e47cafb\`.  
**Runtime do runner:** Node.js v22.23.5.  
**Banco ativo:** nenhum teste de escrita; RLS real não foi testado.

## Resultado

| Grupo | Testes | Aprovados | Falhas |
|---|---:|---:|---:|
| Contexto do tenant | 6 | 6 | 0 |
| Login/autorização de rota | 9 | 9 | 0 |
| Preparador de importação do catálogo | 7 | 7 | 0 |
| Frontend recuperado (guards, localStorage e sintaxe) | 6 | 6 | 0 |
| **Total** | **28** | **28** | **0** |

Os scripts inline do HTML recuperado também passaram na verificação de sintaxe do parser Node.

## Limites

Os testes de contexto/login/importação usam módulos puros, fixtures e cliente Supabase simulado. Os testes de frontend analisam o código recuperado e fazem parse dos scripts inline, sem executar DOM, navegador ou chamadas Supabase. Não são provas de:
- RLS/GRANT em PostgreSQL real;
- Supabase Auth/recuperação de senha real;
- RPCs, triggers e funções SECURITY DEFINER integradas;
- Storage/Realt ime/Edge Functions;
- pedidos, checkout, webhook ou pagamentos sandbox;
- importação real e reconciliação de dados.

O patch do frontend está apenas em \`recovery/reconstructed/frontend/index.html\`; não foi publicado.
