-- Draft only: public catalog RPC for SUSHI multi-restaurant.
-- This file has NOT been applied to either Supabase project.
-- Tested only against a disposable vanilla PostgreSQL 17 fixture.
-- Review output fields and Supabase-specific grants before a future isolated migration.

create or replace function public.public_catalog_by_slug(p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_slug text;
  v_restaurant public.restaurantes%rowtype;
  v_categories jsonb;
  v_products jsonb;
  v_groups jsonb;
  v_adds jsonb;
  v_links jsonb;
  v_fees jsonb;
  v_coupons jsonb;
  v_combo_rows jsonb;
  v_weekday_rows jsonb;
begin
  v_slug := pg_catalog.lower(pg_catalog.btrim(pg_catalog.coalesce(p_slug, '')));

  if pg_catalog.length(v_slug) < 2
     or pg_catalog.length(v_slug) > 63
     or v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    return null;
  end if;

  select r.*
    into v_restaurant
  from public.restaurantes as r
  where r.slug = v_slug;

  if not found then
    return null;
  end if;

  -- The public restaurant fields deliberately match the current customer UI.
  -- pix_chave is a public receiving key in the existing storefront, not an API secret.
  -- Provider credentials, team data, customer records and internal settings are excluded.
  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', c.id,
        'nome', c.nome,
        'ordem', c.ordem,
        'ativo', c.ativo
      )
      order by c.ordem, c.nome, c.id
    ),
    '[]'::jsonb
  )
  into v_categories
  from public.categorias as c
  where c.restaurante_id = v_restaurant.id
    and c.ativo = true;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', p.id,
        'restaurante_id', p.restaurante_id,
        'categoria_id', p.categoria_id,
        'nome', p.nome,
        'descricao', p.descricao,
        'preco', p.preco,
        'promocao_percentual', p.promocao_percentual,
        'emoji', p.emoji,
        'imagem_path', p.imagem_path,
        'disponivel', p.disponivel,
        'ativo', p.ativo,
        'is_combo', p.is_combo,
        'pausa_motivo', p.pausa_motivo,
        'pausa_previsao', p.pausa_previsao
      )
      order by p.nome, p.id
    ),
    '[]'::jsonb
  )
  into v_products
  from public.produtos as p
  where p.restaurante_id = v_restaurant.id
    and p.ativo = true
    and (
      p.categoria_id is null
      or exists (
        select 1
        from public.categorias as c
        where c.id = p.categoria_id
          and c.restaurante_id = v_restaurant.id
      )
    );

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', g.id,
        'nome', g.nome,
        'descricao', g.descricao,
        'ativo', g.ativo,
        'pausa_motivo', g.pausa_motivo,
        'pausa_previsao', g.pausa_previsao
      )
      order by g.nome, g.id
    ),
    '[]'::jsonb
  )
  into v_groups
  from public.grupos_adicionais as g
  where g.restaurante_id = v_restaurant.id
    and g.ativo = true;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', a.id,
        'grupo_id', a.grupo_id,
        'nome', a.nome,
        'descricao', a.descricao,
        'preco', a.preco,
        'ativo', a.ativo,
        'disponivel', a.disponivel,
        'pausa_motivo', a.pausa_motivo,
        'pausa_previsao', a.pausa_previsao
      )
      order by a.nome, a.id
    ),
    '[]'::jsonb
  )
  into v_adds
  from public.adicionais as a
  join public.grupos_adicionais as g
    on g.id = a.grupo_id
   and g.restaurante_id = v_restaurant.id
   and g.ativo = true
  where a.restaurante_id = v_restaurant.id
    and a.ativo = true
    and a.disponivel = true;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'produto_id', link.produto_id,
        'grupo_id', link.grupo_id,
        'obrigatorio', link.obrigatorio,
        'minimo', link.minimo,
        'maximo', link.maximo
      )
      order by link.produto_id, link.grupo_id
    ),
    '[]'::jsonb
  )
  into v_links
  from public.produto_grupos_adicionais as link
  join public.produtos as p
    on p.id = link.produto_id
   and p.restaurante_id = v_restaurant.id
   and p.ativo = true
  join public.grupos_adicionais as g
    on g.id = link.grupo_id
   and g.restaurante_id = v_restaurant.id
   and g.ativo = true
  where link.restaurante_id = v_restaurant.id;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', fee.id,
        'bairro', fee.bairro,
        'valor', fee.valor,
        'ativo', fee.ativo
      )
      order by fee.bairro, fee.id
    ),
    '[]'::jsonb
  )
  into v_fees
  from public.taxas_entrega as fee
  where fee.restaurante_id = v_restaurant.id
    and fee.ativo = true;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'codigo', coupon.codigo,
        'percentual', coupon.percentual,
        'ativo', coupon.ativo,
        'valido_ate', coupon.valido_ate
      )
      order by coupon.codigo
    ),
    '[]'::jsonb
  )
  into v_coupons
  from public.cupons as coupon
  where coupon.restaurante_id = v_restaurant.id
    and coupon.ativo = true;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'combo_produto_id', ci.combo_produto_id,
        'produto_id', ci.produto_id,
        'quantidade', ci.quantidade,
        'ordem', ci.ordem
      )
      order by ci.ordem, ci.combo_produto_id, ci.produto_id
    ),
    '[]'::jsonb
  )
  into v_combo_rows
  from public.combo_itens as ci
  join public.produtos as combo_product
    on combo_product.id = ci.combo_produto_id
   and combo_product.restaurante_id = v_restaurant.id
   and combo_product.ativo = true
  join public.produtos as component_product
    on component_product.id = ci.produto_id
   and component_product.restaurante_id = v_restaurant.id
   and component_product.ativo = true
  where ci.restaurante_id = v_restaurant.id;

  select pg_catalog.coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'produto_id', day_product.produto_id,
        'dia_semana', day_product.dia_semana
      )
      order by day_product.produto_id, day_product.dia_semana
    ),
    '[]'::jsonb
  )
  into v_weekday_rows
  from public.prato_dia_dias as day_product
  join public.produtos as p
    on p.id = day_product.produto_id
   and p.restaurante_id = v_restaurant.id
   and p.ativo = true
  where day_product.restaurante_id = v_restaurant.id;

  return pg_catalog.jsonb_build_object(
    'restaurant', pg_catalog.jsonb_build_object(
      'id', v_restaurant.id,
      'nome', v_restaurant.nome,
      'slug', v_restaurant.slug,
      'horario', v_restaurant.horario,
      'whatsapp', v_restaurant.whatsapp,
      'pix_chave', v_restaurant.pix_chave,
      'tempo_preparo_min', v_restaurant.tempo_preparo_min,
      'pedido_minimo', v_restaurant.pedido_minimo,
      'taxa_padrao', v_restaurant.taxa_padrao,
      'aberto', v_restaurant.aberto
    ),
    'categories', v_categories,
    'products', v_products,
    'groups', v_groups,
    'adds', v_adds,
    'links', v_links,
    'fees', v_fees,
    'coupons', v_coupons,
    'comboRows', v_combo_rows,
    'weekdayRows', v_weekday_rows
  );
end;
$function$;

revoke all on function public.public_catalog_by_slug(text) from public;
grant execute on function public.public_catalog_by_slug(text) to anon, authenticated;
