-- SUSHI + CORONEL: preflight de multi-tenant
-- SOMENTE LEITURA. Pode ser executado em qualquer dos dois projetos.
-- Não contém INSERT, UPDATE, DELETE, DDL, GRANT, REVOKE ou chamada de RPC.
-- Salve os resultados de cada projeto separadamente antes de qualquer migração.

-- 1) Identidade e contagem de cada restaurante.
select r.id, r.nome, r.slug,
       (select count(*) from public.produtos p where p.restaurante_id = r.id) as produtos,
       (select count(*) from public.categorias c where c.restaurante_id = r.id) as categorias,
       (select count(*) from public.grupos_adicionais g where g.restaurante_id = r.id) as grupos_adicionais,
       (select count(*) from public.adicionais a where a.restaurante_id = r.id) as adicionais,
       (select count(*) from public.taxas_entrega t where t.restaurante_id = r.id) as taxas_entrega,
       (select count(*) from public.cupons cp where cp.restaurante_id = r.id) as cupons,
       (select count(*) from public.pedidos o where o.restaurante_id = r.id) as pedidos,
       (select count(*) from public.perfis f where f.restaurante_id = r.id) as perfis
from public.restaurantes r
order by r.slug;

-- 2) Slugs duplicados (deve retornar zero linhas).
select slug, count(*) as quantidade
from public.restaurantes
group by slug
having count(*) > 1;

-- 3) Tabelas públicas, RLS e FORCE RLS.
select c.relname as tabela,
       c.relrowsecurity as rls_habilitado,
       c.relforcerowsecurity as force_rls
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by c.relname;

-- 4) Policies e predicados reais (revisar especialmente anon, OR ativo, true e tabelas filhas).
select tablename, policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

-- 5) GRANTs efetivos de leitura e escrita para anon/authenticated.
select c.relname as tabela,
       has_table_privilege('anon', c.oid, 'SELECT') as anon_select,
       has_table_privilege('anon', c.oid, 'INSERT') as anon_insert,
       has_table_privilege('anon', c.oid, 'UPDATE') as anon_update,
       has_table_privilege('authenticated', c.oid, 'SELECT') as auth_select,
       has_table_privilege('authenticated', c.oid, 'INSERT') as auth_insert,
       has_table_privilege('authenticated', c.oid, 'UPDATE') as auth_update,
       has_table_privilege('authenticated', c.oid, 'DELETE') as auth_delete
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by c.relname;

-- 6) Funções SECURITY DEFINER, search_path e EXECUTE.
select p.proname,
       pg_get_function_identity_arguments(p.oid) as argumentos,
       p.proconfig as configuracao,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as auth_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosecdef
order by p.proname, argumentos;

-- 7) Integridade de catálogo: produto -> categoria.
select p.id as produto_id, p.restaurante_id, p.categoria_id, c.restaurante_id as categoria_restaurante_id
from public.produtos p
left join public.categorias c on c.id = p.categoria_id
where p.categoria_id is not null
  and (c.id is null or c.restaurante_id <> p.restaurante_id);

-- 8) Integridade de catálogo: adicional -> grupo.
select a.id as adicional_id, a.restaurante_id, a.grupo_id, g.restaurante_id as grupo_restaurante_id
from public.adicionais a
left join public.grupos_adicionais g on g.id = a.grupo_id
where g.id is null or g.restaurante_id <> a.restaurante_id;

-- 9) Integridade de catálogo: produto -> grupo de adicionais.
select v.produto_id, v.grupo_id, v.restaurante_id,
       p.restaurante_id as produto_restaurante_id,
       g.restaurante_id as grupo_restaurante_id
from public.produto_grupos_adicionais v
left join public.produtos p on p.id = v.produto_id
left join public.grupos_adicionais g on g.id = v.grupo_id
where p.id is null or g.id is null
   or p.restaurante_id <> v.restaurante_id
   or g.restaurante_id <> v.restaurante_id;

-- 10) Integridade de catálogo: combo e componentes.
select ci.id as combo_item_id, ci.restaurante_id,
       cp.restaurante_id as combo_restaurante_id,
       ip.restaurante_id as item_restaurante_id
from public.combo_itens ci
left join public.produtos cp on cp.id = ci.combo_produto_id
left join public.produtos ip on ip.id = ci.produto_id
where cp.id is null or ip.id is null
   or cp.restaurante_id <> ci.restaurante_id
   or ip.restaurante_id <> ci.restaurante_id;

-- 11) Integridade de catálogo: prato do dia.
select d.id, d.restaurante_id, p.restaurante_id as produto_restaurante_id
from public.prato_dia_dias d
left join public.produtos p on p.id = d.produto_id
where p.id is null or p.restaurante_id <> d.restaurante_id;

-- 12) Integridade de catálogo: adicionais excluídos.
-- Essa tabela não tem restaurante_id; o tenant precisa ser derivado dos dois lados.
select e.produto_id, e.adicional_id,
       p.restaurante_id as produto_restaurante_id,
       a.restaurante_id as adicional_restaurante_id
from public.produto_adicionais_excluidos e
left join public.produtos p on p.id = e.produto_id
left join public.adicionais a on a.id = e.adicional_id
where p.id is null or a.id is null or p.restaurante_id <> a.restaurante_id;

-- 13) Integridade das linhas de pedido com o catálogo.
select i.id as item_id, i.pedido_id, i.produto_id,
       ped.restaurante_id as pedido_restaurante_id,
       p.restaurante_id as produto_restaurante_id
from public.itens_pedido i
join public.pedidos ped on ped.id = i.pedido_id
left join public.produtos p on p.id = i.produto_id
where p.id is null or p.restaurante_id <> ped.restaurante_id;

-- 14) Integridade dos adicionais selecionados em itens de pedido.
select ia.id as item_adicional_id, ia.item_id, ia.adicional_id,
       ped.restaurante_id as pedido_restaurante_id,
       a.restaurante_id as adicional_restaurante_id
from public.itens_adicionais ia
join public.itens_pedido i on i.id = ia.item_id
join public.pedidos ped on ped.id = i.pedido_id
left join public.adicionais a on a.id = ia.adicional_id
where ia.adicional_id is not null
  and (a.id is null or a.restaurante_id <> ped.restaurante_id);

-- 15) Integridade de cliente associado ao pedido.
select ped.id as pedido_id, ped.restaurante_id as pedido_restaurante_id,
       c.id as cliente_id, c.restaurante_id as cliente_restaurante_id
from public.pedidos ped
left join public.clientes c on c.id = ped.cliente_id
where ped.cliente_id is not null
  and (c.id is null or c.restaurante_id <> ped.restaurante_id);

-- 16) Integridade de perfil de funcionário associado a pagamento recebido.
select pg.id as pagamento_id, ped.restaurante_id as pedido_restaurante_id,
       f.restaurante_id as perfil_restaurante_id, pg.recebido_por
from public.pagamentos pg
join public.pedidos ped on ped.id = pg.pedido_id
join public.perfis f on f.id = pg.recebido_por
where pg.recebido_por is not null
  and f.restaurante_id <> ped.restaurante_id;

-- 17) Usuários Auth sem perfil correspondente; revisar antes de convidar/importar contas.
select u.id, u.email, u.created_at
from auth.users u
left join public.perfis p on p.id = u.id
where p.id is null
order by u.created_at;

-- 18) Storage: objetos de som cujo primeiro segmento não corresponde a restaurante existente.
select o.bucket_id, o.name
from storage.objects o
where o.bucket_id = 'pedidos-order-sounds'
  and split_part(o.name, '/', 1) not in (select r.id::text from public.restaurantes r)
order by o.name;

-- 19) Inventário de tabelas adicionais de integração (ex.: Asaas).
select table_name
from information_schema.tables
where table_schema = 'public' and table_type = 'BASE TABLE'
order by table_name;

-- Observação: os resultados 2 e 7–18 devem ser revisados; algumas consultas podem retornar
-- registros antigos intencionalmente órfãos ou referências opcionais nulas. Não corrigir
-- automaticamente. Nenhuma consulta deste arquivo executa alterações.
