-- Draft only. Derived from read-only SUSHI pg_get_functiondef() on 2026-12-09.
-- Not applied to any Supabase project.
-- Preserves current tracking response while resolving the restaurant by validated slug.
-- Empty search_path and schema-qualified table/function references are intentional.

CREATE OR REPLACE FUNCTION public.consultar_pedido(p_codigo text, p_restaurante text DEFAULT 'sushi2'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
declare
  v_cod text := upper(coalesce(p_codigo,''));
  v public.pedidos%rowtype;
  r_id uuid;
  v_slug text;
begin
  if not public.valida_codigo(v_cod) then return null; end if;
  v_slug := lower(trim(coalesce(nullif(p_restaurante,''), 'sushi2')));
  if length(v_slug) < 2 or length(v_slug) > 63 or v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then return null; end if;
  select id into r_id from public.restaurantes where slug = v_slug;
  if r_id is null then return null; end if;

  select * into v
  from public.pedidos
  where restaurante_id = r_id
    and codigo_hash = encode(extensions.digest(v_cod,'sha256'),'hex');

  if not found then return null; end if;

  return jsonb_build_object(
    'pedido_id', v.id,
    'numero', v.numero,
    'modalidade', v.modalidade,
    'status', v.status,
    'motivo_cancelamento', case when v.status = 'cancelado' then v.motivo_cancelamento end,
    'criado_em', v.criado_em,
    'pagamento', (
      select jsonb_build_object(
        'forma', pg.forma,
        'status', pg.status,
        'valor', pg.valor,
        'provedor', pg.provedor,
        'provedor_status', pg.provedor_status
      )
      from public.pagamentos pg
      where pg.pedido_id = v.id
      limit 1
    ),
    'etapas', (
      select coalesce(
        jsonb_agg(jsonb_build_object('status', h.status_novo, 'em', h.criado_em) order by h.criado_em),
        '[]'::jsonb
      )
      from public.historico_status h
      where h.pedido_id = v.id
    )
  );
end
$function$


revoke all on function public.consultar_pedido(text,text) from public;
grant execute on function public.consultar_pedido(text,text) to anon, authenticated;
