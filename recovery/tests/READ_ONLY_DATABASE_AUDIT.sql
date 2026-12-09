-- Auditoria somente leitura: executar primeiro no branch de desenvolvimento.
-- Este arquivo contém exclusivamente SELECTs. Não cria/edita tabelas, políticas ou dados.
-- Compare a saída antes/depois das migrações e guarde os resultados como evidência.

-- 1) Estado de RLS e políticas por tabela.
select c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced,
       count(p.policyname) as policy_count
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
left join pg_policies p on p.schemaname = n.nspname and p.tablename = c.relname
where n.nspname = 'public' and c.relkind = 'r'
group by c.relname, c.relrowsecurity, c.relforcerowsecurity
order by c.relname;

-- 2) Política detalhada: atenção a policies anon sem filtro de tenant.
select tablename, policyname, roles, cmd, permissive,
       coalesce(qual, '') as using_expression,
       coalesce(with_check, '') as check_expression
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

-- 3) Funções privilegiadas: revisar SECURITY DEFINER, search_path e grants EXECUTE.
select p.oid::regprocedure as function_signature,
       p.prosecdef as security_definer,
       coalesce(array_to_string(p.proconfig, ', '), '(default search_path)') as function_config,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
       has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prokind = 'f'
order by p.proname, p.oid::regprocedure::text;

-- 4) Triggers ativos no schema public.
select c.relname as table_name, t.tgname as trigger_name,
       p.proname as trigger_function, pg_get_triggerdef(t.oid) as definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
join pg_proc p on p.oid = t.tgfoid
where n.nspname = 'public' and not t.tgisinternal
order by c.relname, t.tgname;

-- 5) Grants diretos de tabelas para anon/authenticated/service_role.
select grantee, table_name,
       string_agg(privilege_type, ', ' order by privilege_type) as privileges
from information_schema.role_table_grants
where table_schema = 'public'
  and grantee in ('anon', 'authenticated', 'service_role')
group by grantee, table_name
order by table_name, grantee;

-- 6) Integridade de relações entre tenants: todos os contadores devem ser zero.
select 'produto_categoria' as check_name, count(*) as violations
from produtos p join categorias c on c.id = p.categoria_id
where p.restaurante_id <> c.restaurante_id
union all
select 'adicional_grupo', count(*)
from adicionais a join grupos_adicionais g on g.id = a.grupo_id
where a.restaurante_id <> g.restaurante_id
union all
select 'produto_grupo_adicional', count(*)
from produto_grupos_adicionais x
join produtos p on p.id = x.produto_id
join grupos_adicionais g on g.id = x.grupo_id
where x.restaurante_id <> p.restaurante_id
   or x.restaurante_id <> g.restaurante_id
union all
select 'combo_produtos', count(*)
from combo_itens x
join produtos combo on combo.id = x.combo_produto_id
join produtos item on item.id = x.produto_id
where x.restaurante_id <> combo.restaurante_id
   or x.restaurante_id <> item.restaurante_id
union all
select 'prato_dia_produto', count(*)
from prato_dia_dias x join produtos p on p.id = x.produto_id
where x.restaurante_id <> p.restaurante_id
union all
select 'produto_adicional_excluido', count(*)
from produto_adicionais_excluidos x
join produtos p on p.id = x.produto_id
join adicionais a on a.id = x.adicional_id
where p.restaurante_id <> a.restaurante_id
union all
select 'pedido_cliente', count(*)
from pedidos p join clientes c on c.id = p.cliente_id
where p.restaurante_id <> c.restaurante_id
union all
select 'item_pedido_produto', count(*)
from itens_pedido i
join pedidos p on p.id = i.pedido_id
join produtos pr on pr.id = i.produto_id
where p.restaurante_id <> pr.restaurante_id
union all
select 'perfil_restaurante_sem_tenant', count(*)
from perfis pf left join restaurantes r on r.id = pf.restaurante_id
where r.id is null;

-- 7) Totais por tenant para reconciliação da migração.
select r.slug, r.nome,
       (select count(*) from categorias c where c.restaurante_id = r.id) as categorias,
       (select count(*) from produtos p where p.restaurante_id = r.id) as produtos,
       (select count(*) from clientes c where c.restaurante_id = r.id) as clientes,
       (select count(*) from pedidos p where p.restaurante_id = r.id) as pedidos,
       (select coalesce(sum(p.total), 0) from pedidos p where p.restaurante_id = r.id) as total_pedidos
from restaurantes r
order by r.slug;

-- 8) Pagamentos: verificar vínculo entre pagamento e pedido e somatórios.
select r.slug,
       count(*) as pagamentos,
       count(*) filter (where pg.provedor = 'asaas') as pagamentos_asaas,
       count(*) filter (where pg.status::text = 'recebido') as recebidos,
       coalesce(sum(pg.valor), 0) as valor_total
from pagamentos pg
join pedidos p on p.id = pg.pedido_id
join restaurantes r on r.id = p.restaurante_id
group by r.slug
order by r.slug;

-- Observação: consultas de RLS com auth.uid() precisam ser testadas com JWTs de
-- dois usuários sintéticos, um por restaurante, por meio de sessões autenticadas.
-- Uma consulta executada como service_role NÃO prova isolamento, pois essa role
-- ignora RLS. Não inserir usuários de teste em produção.
