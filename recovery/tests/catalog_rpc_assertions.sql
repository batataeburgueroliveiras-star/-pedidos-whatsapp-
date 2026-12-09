-- Assertions execute with role anon to test the public RPC grant.
set role anon;

do $test$
declare
  v_catalog jsonb;
  v_other jsonb;
  v_product_id text := '22222222-2222-4222-8222-222222222202';
  v_sushi_id text := '11111111-1111-4111-8111-111111111102';
begin
  if current_user <> 'anon' then
    raise exception 'assertions are not executing as anon';
  end if;

  if has_table_privilege('anon', 'public.produtos', 'SELECT') then
    raise exception 'anon must not SELECT the base products table';
  end if;
  if has_table_privilege('anon', 'public.restaurantes', 'SELECT') then
    raise exception 'anon must not SELECT the base restaurants table';
  end if;

  v_catalog := public.public_catalog_by_slug('  CORONEL-GASTROBAR  ');
  if v_catalog is null then raise exception 'CORONEL catalog unexpectedly NULL'; end if;
  if v_catalog #>> '{restaurant,slug}' <> 'coronel-gastrobar' then
    raise exception 'slug normalization failed';
  end if;
  if v_catalog #>> '{restaurant,nome}' <> 'Coronel sintético' then
    raise exception 'wrong restaurant returned';
  end if;
  if v_catalog #>> '{restaurant,pix_chave}' <> 'pix-coronel-public' then
    raise exception 'public receiving key should be returned for current customer UI';
  end if;

  if pg_catalog.jsonb_array_length(v_catalog->'categories') <> 1 then
    raise exception 'wrong category count';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'products') <> 2 then
    raise exception 'expected only 2 active products with same-tenant categories, got %',
      pg_catalog.jsonb_array_length(v_catalog->'products');
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'groups') <> 1 then
    raise exception 'inactive group leaked into catalog';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'adds') <> 1 then
    raise exception 'addon from another tenant or inactive group leaked';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'links') <> 1 then
    raise exception 'cross-tenant product/group link leaked';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'fees') <> 1 then
    raise exception 'fee filter failed';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'coupons') <> 1 then
    raise exception 'inactive coupon leaked';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'comboRows') <> 1 then
    raise exception 'cross-tenant combo component leaked';
  end if;
  if pg_catalog.jsonb_array_length(v_catalog->'weekdayRows') <> 1 then
    raise exception 'cross-tenant weekday product leaked';
  end if;

  if not (v_catalog->'products' @> pg_catalog.jsonb_build_array(
    pg_catalog.jsonb_build_object('id', v_product_id)
  )) then
    raise exception 'expected Coronel product missing';
  end if;
  if v_catalog::text like '%' || v_sushi_id || '%' then
    raise exception 'SUSHI UUID leaked into CORONEL catalog';
  end if;
  if v_catalog::text like '%Hot roll%' then
    raise exception 'SUSHI product leaked into CORONEL catalog';
  end if;

  v_other := public.public_catalog_by_slug('sushi2');
  if v_other is null or v_other #>> '{restaurant,slug}' <> 'sushi2' then
    raise exception 'SUSHI catalog lookup failed';
  end if;
  if pg_catalog.jsonb_array_length(v_other->'products') <> 1 then
    raise exception 'SUSHI product isolation failed';
  end if;
  if v_other::text like '%Burger simples%' then
    raise exception 'CORONEL product leaked into SUSHI catalog';
  end if;

  if public.public_catalog_by_slug('does-not-exist') is not null then
    raise exception 'unknown slug must return NULL';
  end if;
  if public.public_catalog_by_slug('../coronel-gastrobar') is not null then
    raise exception 'malformed slug must return NULL';
  end if;
end;
$test$;

reset role;

do $grants$
begin
  if has_function_privilege('anon', 'public.public_catalog_by_slug(text)', 'EXECUTE') is not true then
    raise exception 'anon must have EXECUTE';
  end if;
  if has_function_privilege('authenticated', 'public.public_catalog_by_slug(text)', 'EXECUTE') is not true then
    raise exception 'authenticated must have EXECUTE';
  end if;
  if exists (
    select 1
    from pg_catalog.pg_proc as p
    cross join lateral pg_catalog.aclexplode(
      coalesce(p.proacl, pg_catalog.acldefault('f', p.proowner))
    ) as acl
    where p.oid = 'public.public_catalog_by_slug(text)'::pg_catalog.regprocedure
      and acl.grantee = 0
      and acl.privilege_type = 'EXECUTE'
  ) then
    raise exception 'PUBLIC must not have EXECUTE';
  end if;
end;
$grants$;
