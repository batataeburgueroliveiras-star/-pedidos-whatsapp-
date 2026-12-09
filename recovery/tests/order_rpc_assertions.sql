-- Two-tenant end-to-end test of SUSHI-derived create-order and tracking RPC drafts.
-- Only synthetic PostgreSQL 17 fixture data is used.
set role anon;

do $orders$
declare
  v_cor_id uuid := '22222222-2222-4222-8222-222222222222';
  v_sushi_id uuid := '11111111-1111-4111-8111-111111111111';
  v_cor_product uuid := '22222222-2222-4222-8222-222222222202';
  v_sushi_product uuid := '11111111-1111-4111-8111-111111111102';
  v_cor_addon uuid := '22222222-2222-4222-8222-222222222208';
  v_sushi_addon uuid := '11111111-1111-4111-8111-111111111104';
  v_cor_result jsonb;
  v_repeat jsonb;
  v_sushi_result jsonb;
  v_online_result jsonb;
  v_bad jsonb;
  v_track jsonb;
  v_order_id uuid;
  v_count integer;
begin
  if current_user <> 'anon' then raise exception 'order assertions must execute as anon'; end if;
  if has_table_privilege('anon','public.pedidos','SELECT')
     or has_table_privilege('anon','public.pedidos','INSERT')
     or has_table_privilege('anon','public.pagamentos','SELECT') then
    raise exception 'anon must not have direct order/payment table access';
  end if;

  -- CORONEL delivery: uppercase slug normalization, required add-on, price/coupon/fee/troco.
  v_cor_result := public.criar_pedido(pg_catalog.jsonb_build_object(
    'restaurante','CORONEL-GASTROBAR',
    'token','cor-token-0001',
    'codigo','ABCDEFGH23',
    'modalidade','entrega',
    'cliente',pg_catalog.jsonb_build_object('nome','Cliente Coronel','telefone','5522222222201'),
    'pagamento',pg_catalog.jsonb_build_object('forma','dinheiro','troco_para','100'),
    'cupom','CORONEL10',
    'observacoes','Teste tenant',
    'endereco',pg_catalog.jsonb_build_object('rua','Rua A','numero','10','bairro','Centro','complemento','','referencia',''),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'produto_id',v_cor_product,'quantidade',2,'adicionais',pg_catalog.jsonb_build_array(v_cor_addon)
    ))
  ));
  if v_cor_result->>'reenviado' <> 'false' then raise exception 'first CORONEL order should not be a resend'; end if;
  if (v_cor_result->>'total')::numeric <> 58.82 then
    raise exception 'server price/coupon/fee calculation mismatch: %',v_cor_result->>'total';
  end if;
  v_order_id := (v_cor_result->>'pedido_id')::uuid;
  if not exists(select 1 from public.pedidos where id=v_order_id and restaurante_id=v_cor_id and status='novo') then
    raise exception 'CORONEL order was not persisted under CORONEL tenant';
  end if;
  if not exists(select 1 from public.itens_pedido where pedido_id=v_order_id and nome_snapshot='Burger simples' and quantidade=2) then
    raise exception 'order item snapshot mismatch';
  end if;
  if not exists(select 1 from public.itens_adicionais where item_id in (select id from public.itens_pedido where pedido_id=v_order_id) and nome_snapshot='Ao ponto') then
    raise exception 'add-on snapshot missing';
  end if;
  if not exists(select 1 from public.enderecos_entrega where pedido_id=v_order_id and bairro='Centro') then
    raise exception 'delivery address missing';
  end if;
  if not exists(select 1 from public.pagamentos where pedido_id=v_order_id and forma='dinheiro' and valor=58.82 and troco_para=100) then
    raise exception 'payment row mismatch';
  end if;

  -- Same tenant + token returns the first order without duplication.
  v_repeat := public.criar_pedido(pg_catalog.jsonb_build_object(
    'restaurante','coronel-gastrobar','token','cor-token-0001','codigo','ABCDEFGH23','modalidade','entrega',
    'cliente',pg_catalog.jsonb_build_object('nome','Cliente Coronel','telefone','5522222222201'),
    'pagamento',pg_catalog.jsonb_build_object('forma','dinheiro','troco_para','100'),
    'cupom','CORONEL10',
    'endereco',pg_catalog.jsonb_build_object('rua','Rua A','numero','10','bairro','Centro'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_cor_product,'quantidade',2,'adicionais',pg_catalog.jsonb_build_array(v_cor_addon)))
  ));
  if v_repeat->>'reenviado' <> 'true' or (v_repeat->>'pedido_id')::uuid <> v_order_id then
    raise exception 'same-tenant idempotent retry did not return existing order';
  end if;
  select count(*) into v_count from public.pedidos where restaurante_id=v_cor_id;
  if v_count <> 1 then raise exception 'idempotency created duplicate CORONEL order'; end if;

  -- No slug retains the legacy SUSHI default; the same idempotency token is tenant-scoped.
  v_sushi_result := public.criar_pedido(pg_catalog.jsonb_build_object(
    'token','sushi-token-001','codigo','HGFEDCBA23','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Cliente Gushi','telefone','5511111111101'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_sushi_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array()))
  ));
  if v_sushi_result->>'reenviado' <> 'false' then raise exception 'legacy Gushi order creation failed'; end if;
  if not exists(select 1 from public.pedidos where id=(v_sushi_result->>'pedido_id')::uuid and restaurante_id=v_sushi_id) then
    raise exception 'legacy default did not resolve to Gushi';
  end if;

  v_sushi_result := public.criar_pedido(pg_catalog.jsonb_build_object(
    'token','cor-token-0001','codigo','JKABCDEFG2','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Outro Cliente Gushi','telefone','5511111111102'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_sushi_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array()))
  ));
  if not exists(select 1 from public.pedidos where id=(v_sushi_result->>'pedido_id')::uuid and restaurante_id=v_sushi_id) then
    raise exception 'idempotency token was not tenant-scoped';
  end if;

  -- Foreign product injection must fail closed.
  v_bad := pg_catalog.jsonb_build_object(
    'restaurante','coronel-gastrobar','token','cor-bad-prod-001','codigo','LMABCDEFG2','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Tentativa','telefone','5522222222299'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_sushi_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array()))
  );
  begin
    perform public.criar_pedido(v_bad);
    raise exception using errcode='XX000', message='foreign product injection unexpectedly succeeded';
  exception when sqlstate 'P0001' then null;
  end;

  -- Foreign add-on injection must fail closed.
  v_bad := pg_catalog.jsonb_build_object(
    'restaurante','coronel-gastrobar','token','cor-bad-add-001','codigo','NPABCDEFG2','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Tentativa','telefone','5522222222298'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_cor_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array(v_sushi_addon)))
  );
  begin
    perform public.criar_pedido(v_bad);
    raise exception using errcode='XX000', message='foreign add-on injection unexpectedly succeeded';
  exception when sqlstate 'P0001' then null;
  end;

  -- A required add-on group cannot be omitted.
  v_bad := pg_catalog.jsonb_build_object(
    'restaurante','coronel-gastrobar','token','cor-no-addon-01','codigo','QABCDEFG23','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Tentativa','telefone','5522222222297'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_cor_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array()))
  );
  begin
    perform public.criar_pedido(v_bad);
    raise exception using errcode='XX000', message='required add-on group was omitted';
  exception when sqlstate '22023' then null;
  end;

  -- Invalid slug is rejected, not redirected to a default tenant.
  v_bad := pg_catalog.jsonb_build_object(
    'restaurante','../coronel','token','cor-invalid-slug','codigo','RSTUVWXY23','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Tentativa','telefone','5522222222296'),
    'pagamento',pg_catalog.jsonb_build_object('forma','pix_chave'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_cor_product,'quantidade',1,'adicionais',pg_catalog.jsonb_build_array(v_cor_addon)))
  );
  begin
    perform public.criar_pedido(v_bad);
    raise exception using errcode='XX000', message='invalid slug unexpectedly succeeded';
  exception when sqlstate '22023' then null;
  end;

  -- Online payment method remains accepted by the SUSHI-derived function.
  v_online_result := public.criar_pedido(pg_catalog.jsonb_build_object(
    'restaurante','coronel-gastrobar','token','cor-online-0001','codigo','TUVWXYZ234','modalidade','retirada',
    'cliente',pg_catalog.jsonb_build_object('nome','Cliente Online','telefone','5522222222202'),
    'pagamento',pg_catalog.jsonb_build_object('forma','cartao_online'),
    'itens',pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('produto_id',v_cor_product,'quantidade',2,'adicionais',pg_catalog.jsonb_build_array(v_cor_addon)))
  ));
  if not exists(select 1 from public.pagamentos where pedido_id=(v_online_result->>'pedido_id')::uuid and forma='cartao_online' and status='pendente') then
    raise exception 'online payment flow was not preserved';
  end if;

  -- Track lookup is scoped by slug; another tenant cannot track the same code.
  v_track := public.consultar_pedido('ABCDEFGH23','CORONEL-GASTROBAR');
  if v_track is null or (v_track->>'pedido_id')::uuid <> v_order_id then
    raise exception 'CORONEL tracking lookup failed';
  end if;
  if public.consultar_pedido('ABCDEFGH23','sushi2') is not null then
    raise exception 'cross-tenant tracking exposed CORONEL order to Gushi';
  end if;
  if public.consultar_pedido('HGFEDCBA23') is null then
    raise exception 'legacy default Gushi tracking lookup failed';
  end if;
  if public.consultar_pedido('ABCDEFGH23','../coronel') is not null then
    raise exception 'malformed tracking slug returned an order';
  end if;
end;
$orders$;

reset role;

do $rpc_grants$
begin
  if not has_function_privilege('anon','public.criar_pedido(jsonb)','EXECUTE') then
    raise exception 'anon cannot execute create-order RPC';
  end if;
  if not has_function_privilege('anon','public.consultar_pedido(text,text)','EXECUTE') then
    raise exception 'anon cannot execute tracking RPC';
  end if;
  if exists (
    select 1 from pg_proc p cross join lateral pg_catalog.aclexplode(
      coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))
    ) as acl
    where p.oid in (
      'public.criar_pedido(jsonb)'::pg_catalog.regprocedure,
      'public.consultar_pedido(text,text)'::pg_catalog.regprocedure
    ) and acl.grantee=0 and acl.privilege_type='EXECUTE'
  ) then
    raise exception 'PUBLIC still has EXECUTE on an order RPC';
  end if;
end;
$rpc_grants$;
