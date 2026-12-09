-- Synthetic tables/helpers required to execute tenant-aware order RPC drafts.
-- Run after catalog_rpc_fixture.sql. Disposable PostgreSQL 17 only.

create type public.modalidade_pedido as enum ('entrega','retirada');
create type public.status_pedido as enum ('novo','aceito','preparo','pronto','rota','concluido','cancelado');
create type public.forma_pagamento as enum ('pix_chave','dinheiro','cartao_entrega','cartao_retirada','pix_online','cartao_online');
create type public.status_pagamento as enum ('pendente','recebido','recusado','estornado');

create schema extensions;
create function extensions.digest(data text, algorithm text)
returns bytea language sql immutable set search_path = ''
as $digest$
  select pg_catalog.decode(pg_catalog.md5(data) || pg_catalog.md5(data), 'hex')
$digest$;

create function public.valida_codigo(p text)
returns boolean language sql immutable set search_path = ''
as $validate$
  select p ~ '^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{10}$'
$validate$;

create function public.horario_modalidade_aberta(
  p_horario text,
  p_modalidade text,
  p_agora timestamptz default pg_catalog.now()
)
returns boolean language sql stable set search_path = ''
as $hours$
  select p_modalidade in ('entrega','retirada')
$hours$;

update public.restaurantes set aberto = true
where slug in ('sushi2','coronel-gastrobar');

create table public.clientes (
  id uuid primary key default gen_random_uuid(),
  restaurante_id uuid not null references public.restaurantes(id),
  nome text not null,
  telefone text not null,
  unique (restaurante_id,telefone)
);

create table public.pedidos (
  id uuid primary key default gen_random_uuid(),
  numero bigint generated always as identity unique,
  restaurante_id uuid not null references public.restaurantes(id),
  cliente_id uuid not null references public.clientes(id),
  modalidade public.modalidade_pedido not null,
  status public.status_pedido not null,
  subtotal numeric not null,
  desconto numeric not null,
  taxa_entrega numeric not null,
  total numeric not null,
  cupom_codigo text,
  observacoes text not null default '',
  codigo_hash text not null,
  token_idempotencia text not null,
  criado_em timestamptz not null default now(),
  motivo_cancelamento text,
  unique (restaurante_id,token_idempotencia),
  unique (restaurante_id,codigo_hash)
);

create table public.enderecos_entrega (
  pedido_id uuid primary key references public.pedidos(id),
  rua text not null,
  numero text not null,
  complemento text not null default '',
  bairro text not null,
  referencia text not null default ''
);

create table public.itens_pedido (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos(id),
  produto_id uuid not null references public.produtos(id),
  nome_snapshot text not null,
  preco_unitario numeric not null,
  quantidade integer not null,
  observacao text not null default ''
);

create table public.itens_adicionais (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.itens_pedido(id),
  adicional_id uuid references public.adicionais(id),
  nome_snapshot text not null,
  preco_snapshot numeric not null
);

create table public.pagamentos (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null unique references public.pedidos(id),
  forma public.forma_pagamento not null,
  status public.status_pagamento not null,
  valor numeric not null,
  troco_para numeric,
  provedor text,
  provedor_status text
);

create table public.historico_status (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos(id),
  status_anterior public.status_pedido,
  status_novo public.status_pedido not null,
  perfil_id uuid,
  motivo text,
  criado_em timestamptz not null default now()
);

alter table public.clientes enable row level security;
alter table public.pedidos enable row level security;
alter table public.enderecos_entrega enable row level security;
alter table public.itens_pedido enable row level security;
alter table public.itens_adicionais enable row level security;
alter table public.pagamentos enable row level security;
alter table public.historico_status enable row level security;

revoke all on public.clientes,public.pedidos,public.enderecos_entrega,
  public.itens_pedido,public.itens_adicionais,public.pagamentos,public.historico_status
from anon,authenticated;

revoke all on function public.valida_codigo(text) from public;
revoke all on function public.horario_modalidade_aberta(text,text,timestamptz) from public;
grant execute on function public.valida_codigo(text) to anon,authenticated;
grant execute on function public.horario_modalidade_aberta(text,text,timestamptz) to anon,authenticated;
