-- Draft only. Derived from read-only pg_get_functiondef() of SUSHI production on 2026-12-09.
-- Not applied to any Supabase project.
-- Preserves SUSHI server-side pricing, coupon, delivery, idempotency and online-payment behavior.
-- Dynamically resolves the restaurant slug and adds tenant checks to catalog relationships and snapshots.
-- search_path is empty and all shared tables/types/helper functions are schema-qualified.
-- Test in an isolated PostgreSQL/Auth environment before any real migration.

CREATE OR REPLACE FUNCTION public.criar_pedido(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
declare
  r public.restaurantes%rowtype;
  v_mod text := p->>'modalidade';
  v_token text := p->>'token';
  v_cod text := upper(coalesce(p->>'codigo',''));
  v_nome text := trim(coalesce(p#>>'{cliente,nome}',''));
  v_tel text := regexp_replace(coalesce(p#>>'{cliente,telefone}',''),'\D','','g');
  v_slug text;
  v_forma text := p#>>'{pagamento,forma}';
  v_troco_txt text := nullif(p#>>'{pagamento,troco_para}','');
  v_troco numeric := null;
  v_obs text := left(coalesce(p->>'observacoes',''),300);
  v_cupom text := nullif(upper(trim(coalesce(p->>'cupom',''))),'');
  itens jsonb := coalesce(p->'itens','[]'::jsonb);
  v_subtotal numeric := 0;
  v_desc numeric := 0;
  v_pct int;
  v_taxa numeric := 0;
  v_total numeric;
  v_pedido_id uuid;
  v_cliente_id uuid;
  v_existente public.pedidos%rowtype;
  v_num bigint;
  it jsonb; v_prod public.produtos%rowtype; v_qtd int; v_ad public.adicionais%rowtype; v_ad_total numeric; v_unit numeric;
  ad_id text; v_item_id uuid;
  v_group record;
  v_selected_count integer;
  v_max_allowed integer;
begin
  if v_token is null or length(v_token) < 8 or length(v_token) > 80 then
    raise exception 'token inválido' using errcode = '22023';
  end if;
  if not public.valida_codigo(v_cod) then raise exception 'código de acompanhamento inválido' using errcode = '22023'; end if;
  v_slug := lower(trim(coalesce(nullif(p->>'restaurante',''), 'sushi2')));
  if length(v_slug) < 2 or length(v_slug) > 63 or v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    raise exception 'restaurante inválido' using errcode = '22023';
  end if;
  select * into r from public.restaurantes where slug = v_slug;
  if not found then raise exception 'restaurante não encontrado' using errcode = 'P0002'; end if;

  -- Idempotência: o mesmo token devolve o pedido já criado, sem gravar de novo
  select * into v_existente from public.pedidos where restaurante_id = r.id and token_idempotencia = v_token;
  if found then
    return jsonb_build_object('pedido_id', v_existente.id, 'numero', v_existente.numero, 'total', v_existente.total, 'status', v_existente.status, 'reenviado', true);
  end if;

  if not r.aberto or not public.horario_modalidade_aberta(r.horario, v_mod) then raise exception 'restaurante fechado para esta modalidade e horário' using errcode = 'P0001'; end if;
  if v_mod is null or v_mod not in ('entrega','retirada') then raise exception 'modalidade inválida' using errcode = '22023'; end if;
  if length(v_nome) < 2 or length(v_nome) > 80 then raise exception 'nome inválido' using errcode = '22023'; end if;
  if length(v_tel) < 10 or length(v_tel) > 13 then raise exception 'telefone inválido' using errcode = '22023'; end if;
  if jsonb_typeof(itens) <> 'array' or jsonb_array_length(itens) = 0 or jsonb_array_length(itens) > 50 then
    raise exception 'itens inválidos' using errcode = '22023';
  end if;

  -- Itens: produto e adicional precisam estar ativos, disponíveis e ligados entre si no banco
  for it in select * from jsonb_array_elements(itens) loop
    if (it->>'quantidade') is null or (it->>'quantidade') !~ '^[0-9]+$' or (it->>'quantidade')::int < 1 or (it->>'quantidade')::int > 50 then
      raise exception 'quantidade inválida' using errcode = '22023';
    end if;
    select * into v_prod from public.produtos where id = (it->>'produto_id')::uuid and restaurante_id = r.id and ativo and disponivel;
    if not found then raise exception 'produto indisponível' using errcode = 'P0001'; end if;
    v_ad_total := 0;
    for ad_id in select jsonb_array_elements_text(coalesce(it->'adicionais','[]'::jsonb)) loop
      select a.* into v_ad from public.adicionais a
        join public.grupos_adicionais g on g.id = a.grupo_id and g.restaurante_id = r.id
        join public.produto_grupos_adicionais pg on pg.grupo_id = g.id and pg.produto_id = v_prod.id and pg.restaurante_id = r.id
        where a.id = ad_id::uuid and a.restaurante_id = r.id and a.ativo and a.disponivel and g.ativo;
      if not found then raise exception 'adicional indisponível para este produto' using errcode = 'P0001'; end if;
      v_ad_total := v_ad_total + v_ad.preco;
    end loop;
    -- Validação no banco dos limites de cada grupo de adicionais.
    if jsonb_typeof(coalesce(it->'adicionais', '[]'::jsonb)) <> 'array' then
      raise exception 'lista de adicionais inválida' using errcode = '22023';
    end if;
    if jsonb_array_length(coalesce(it->'adicionais', '[]'::jsonb)) > 50 then
      raise exception 'quantidade de adicionais inválida' using errcode = '22023';
    end if;
    if jsonb_array_length(coalesce(it->'adicionais', '[]'::jsonb)) <> (
      select count(distinct picked.value)
      from jsonb_array_elements_text(coalesce(it->'adicionais', '[]'::jsonb)) as picked(value)
    ) then
      raise exception 'adicionais duplicados' using errcode = '22023';
    end if;

    for v_group in
      select pg.grupo_id, pg.obrigatorio, pg.minimo, pg.maximo, g.nome
      from public.produto_grupos_adicionais pg
      join public.grupos_adicionais g on g.id = pg.grupo_id
      where pg.produto_id = v_prod.id and pg.restaurante_id = r.id and g.restaurante_id = r.id and g.ativo
    loop
      select count(distinct a.id) into v_selected_count
      from jsonb_array_elements_text(coalesce(it->'adicionais', '[]'::jsonb)) as picked(value)
      join public.adicionais a on a.id = picked.value::uuid
      where a.grupo_id = v_group.grupo_id
        and a.restaurante_id = r.id
        and a.ativo and a.disponivel;

      select case when coalesce(v_group.maximo, 0) > 0 then v_group.maximo
                  else count(*)::integer end
        into v_max_allowed
      from public.adicionais a
      where a.grupo_id = v_group.grupo_id
        and a.restaurante_id = r.id
        and a.ativo and a.disponivel;

      if v_selected_count < greatest(coalesce(v_group.minimo, 0), case when v_group.obrigatorio then 1 else 0 end) then
        raise exception 'selecione mais opções no grupo %', v_group.nome using errcode = '22023';
      end if;
      if v_selected_count > v_max_allowed then
        raise exception 'selecione menos opções no grupo %', v_group.nome using errcode = '22023';
      end if;
    end loop;

    v_unit := round(v_prod.preco * (1 - v_prod.promocao_percentual / 100.0) + v_ad_total, 2);
    v_subtotal := v_subtotal + round(v_unit * (it->>'quantidade')::int, 2);
  end loop;
  v_subtotal := round(v_subtotal, 2);

  -- Cupom: desconto calculado no banco
  if v_cupom is not null then
    select c.percentual into v_pct from public.cupons c
      where c.restaurante_id = r.id and c.codigo = v_cupom and c.ativo and (c.valido_ate is null or c.valido_ate > now());
    if not found then raise exception 'cupom inválido ou vencido' using errcode = 'P0001'; end if;
    v_desc := round(v_subtotal * v_pct / 100.0, 2);
  end if;

  if v_subtotal - v_desc < r.pedido_minimo then
    raise exception 'pedido abaixo do valor mínimo de %', r.pedido_minimo using errcode = 'P0001';
  end if;

  -- Entrega: taxa vem da tabela de bairros ativos
  if v_mod = 'entrega' then
    if coalesce(p#>>'{endereco,rua}','') = '' or coalesce(p#>>'{endereco,numero}','') = '' or coalesce(p#>>'{endereco,bairro}','') = '' then
      raise exception 'endereço incompleto' using errcode = '22023';
    end if;
    select t.valor into v_taxa from public.taxas_entrega t
      where t.restaurante_id = r.id and t.ativo and lower(t.bairro) = lower(trim(p#>>'{endereco,bairro}'));
    if not found then
      if exists (select 1 from public.taxas_entrega t where t.restaurante_id = r.id and t.ativo) then
        raise exception 'bairro não atendido para entrega' using errcode = 'P0001';
      elsif coalesce(r.taxa_padrao, 0) > 0 then
        v_taxa := r.taxa_padrao;
      else
        raise exception 'configure a taxa padrão ou as taxas por bairro' using errcode = 'P0001';
      end if;
    end if;
  end if;

  v_total := v_subtotal - v_desc + v_taxa;

  -- Pagamento compatível com a modalidade; online ainda não configurado
  if v_forma is null then raise exception 'forma de pagamento obrigatória' using errcode = '22023'; end if;
  if v_mod = 'entrega' and v_forma not in ('pix_chave','pix_online','dinheiro','cartao_entrega','cartao_online') then
    raise exception 'forma de pagamento indisponível para entrega' using errcode = 'P0001';
  end if;
  if v_mod = 'retirada' and v_forma not in ('pix_chave','pix_online','dinheiro','cartao_retirada','cartao_online') then
    raise exception 'forma de pagamento indisponível para retirada' using errcode = 'P0001';
  end if;
  if v_forma = 'dinheiro' and v_troco_txt is not null then
    v_troco := v_troco_txt::numeric;
    if v_troco < v_total then raise exception 'o troco precisa ser igual ou maior que o total' using errcode = '22023'; end if;
  end if;

  -- Gravação
  insert into public.clientes (restaurante_id, nome, telefone) values (r.id, v_nome, v_tel)
    on conflict (restaurante_id, telefone) do update set nome = excluded.nome
    returning id into v_cliente_id;

  insert into public.pedidos (restaurante_id, cliente_id, modalidade, status, subtotal, desconto, taxa_entrega, total, cupom_codigo, observacoes, codigo_hash, token_idempotencia)
    values (r.id, v_cliente_id, v_mod::public.modalidade_pedido, 'novo', v_subtotal, v_desc, v_taxa, v_total, v_cupom, v_obs,
            encode(extensions.digest(v_cod, 'sha256'), 'hex'), v_token)
    on conflict (restaurante_id, token_idempotencia) do nothing
    returning id, numero into v_pedido_id, v_num;

  -- Concorrência: outro envio com o mesmo token venceu a corrida
  if v_pedido_id is null then
    select * into v_existente from public.pedidos where restaurante_id = r.id and token_idempotencia = v_token;
    return jsonb_build_object('pedido_id', v_existente.id, 'numero', v_existente.numero, 'total', v_existente.total, 'status', v_existente.status, 'reenviado', true);
  end if;

  if v_mod = 'entrega' then
    insert into public.enderecos_entrega (pedido_id, rua, numero, complemento, bairro, referencia)
      values (v_pedido_id, left(p#>>'{endereco,rua}',120), left(p#>>'{endereco,numero}',10), left(coalesce(p#>>'{endereco,complemento}',''),60),
              left(trim(p#>>'{endereco,bairro}'),60), left(coalesce(p#>>'{endereco,referencia}',''),120));
  end if;

  -- Itens gravados com nome e preço do momento da compra (histórico preservado)
  for it in select * from jsonb_array_elements(itens) loop
    select * into v_prod from public.produtos where id = (it->>'produto_id')::uuid and restaurante_id = r.id;
    if not found then raise exception 'produto não pertence ao restaurante do pedido' using errcode = 'P0001'; end if;
    v_ad_total := 0;
    for ad_id in select jsonb_array_elements_text(coalesce(it->'adicionais','[]'::jsonb)) loop
      select * into v_ad from public.adicionais where id = ad_id::uuid and restaurante_id = r.id;
      if not found then raise exception 'adicional não pertence ao restaurante do pedido' using errcode = 'P0001'; end if;
      v_ad_total := v_ad_total + v_ad.preco;
    end loop;
    v_unit := round(v_prod.preco * (1 - v_prod.promocao_percentual / 100.0) + v_ad_total, 2);
    insert into public.itens_pedido (pedido_id, produto_id, nome_snapshot, preco_unitario, quantidade, observacao)
      values (v_pedido_id, v_prod.id, v_prod.nome, v_unit, (it->>'quantidade')::int, left(coalesce(it->>'observacao',''),200))
      returning id into v_item_id;
    for ad_id in select jsonb_array_elements_text(coalesce(it->'adicionais','[]'::jsonb)) loop
      select * into v_ad from public.adicionais where id = ad_id::uuid and restaurante_id = r.id;
      if not found then raise exception 'adicional não pertence ao restaurante do pedido' using errcode = 'P0001'; end if;
      insert into public.itens_adicionais (item_id, adicional_id, nome_snapshot, preco_snapshot) values (v_item_id, v_ad.id, v_ad.nome, v_ad.preco);
    end loop;
  end loop;

  insert into public.pagamentos (pedido_id, forma, status, valor, troco_para)
    values (v_pedido_id, v_forma::public.forma_pagamento, 'pendente', v_total, v_troco);
  insert into public.historico_status (pedido_id, status_anterior, status_novo, perfil_id, motivo)
    values (v_pedido_id, null, 'novo', null, 'pedido criado pelo cliente');

  return jsonb_build_object('pedido_id', v_pedido_id, 'numero', v_num, 'subtotal', v_subtotal, 'desconto', v_desc,
    'taxa', v_taxa, 'total', v_total, 'status', 'novo', 'reenviado', false);
end $function$;

revoke all on function public.criar_pedido(jsonb) from public;
grant execute on function public.criar_pedido(jsonb) to anon, authenticated;
