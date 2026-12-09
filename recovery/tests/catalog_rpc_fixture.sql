-- Disposable PostgreSQL 17 test fixture only. Never run against Supabase production.
create role anon nologin;
create role authenticated nologin;

create table public.restaurantes (
  id uuid primary key,
  nome text not null,
  slug text not null unique,
  horario text not null default '',
  whatsapp text not null default '',
  pix_chave text not null default '',
  tempo_preparo_min integer not null default 25,
  pedido_minimo numeric not null default 0,
  taxa_padrao numeric not null default 0,
  aberto boolean not null default false
);

create table public.categorias (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  nome text not null,
  ordem integer not null default 0,
  ativo boolean not null default true
);

create table public.produtos (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  categoria_id uuid references public.categorias(id),
  nome text not null,
  descricao text not null default '',
  preco numeric not null,
  promocao_percentual smallint not null default 0,
  emoji text not null default '🍽️',
  imagem_path text,
  disponivel boolean not null default true,
  ativo boolean not null default true,
  is_combo boolean not null default false,
  pausa_motivo text,
  pausa_previsao timestamptz
);

create table public.grupos_adicionais (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  nome text not null,
  descricao text not null default '',
  ativo boolean not null default true,
  pausa_motivo text,
  pausa_previsao timestamptz
);

create table public.adicionais (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  grupo_id uuid not null references public.grupos_adicionais(id),
  nome text not null,
  descricao text not null default '',
  preco numeric not null,
  ativo boolean not null default true,
  disponivel boolean not null default true,
  pausa_motivo text,
  pausa_previsao timestamptz
);

create table public.produto_grupos_adicionais (
  produto_id uuid not null references public.produtos(id),
  grupo_id uuid not null references public.grupos_adicionais(id),
  obrigatorio boolean not null default false,
  minimo integer not null default 0,
  maximo integer not null default 1,
  restaurante_id uuid not null references public.restaurantes(id),
  primary key (produto_id, grupo_id)
);

create table public.taxas_entrega (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  bairro text not null,
  valor numeric not null,
  ativo boolean not null default true
);

create table public.cupons (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  codigo text not null,
  percentual smallint not null,
  ativo boolean not null default true,
  valido_ate timestamptz
);

create table public.combo_itens (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  combo_produto_id uuid not null references public.produtos(id),
  produto_id uuid not null references public.produtos(id),
  quantidade integer not null default 1,
  ordem integer not null default 0
);

create table public.prato_dia_dias (
  id uuid primary key,
  restaurante_id uuid not null references public.restaurantes(id),
  produto_id uuid not null references public.produtos(id),
  dia_semana smallint not null
);

-- Public catalog data is read only through the SECURITY DEFINER RPC in this fixture.
alter table public.restaurantes enable row level security;
alter table public.categorias enable row level security;
alter table public.produtos enable row level security;
alter table public.grupos_adicionais enable row level security;
alter table public.adicionais enable row level security;
alter table public.produto_grupos_adicionais enable row level security;
alter table public.taxas_entrega enable row level security;
alter table public.cupons enable row level security;
alter table public.combo_itens enable row level security;
alter table public.prato_dia_dias enable row level security;

revoke all on public.restaurantes, public.categorias, public.produtos,
  public.grupos_adicionais, public.adicionais, public.produto_grupos_adicionais,
  public.taxas_entrega, public.cupons, public.combo_itens, public.prato_dia_dias
from anon, authenticated;

insert into public.restaurantes
  (id,nome,slug,horario,whatsapp,pix_chave,tempo_preparo_min,pedido_minimo,taxa_padrao,aberto)
values
  ('11111111-1111-4111-8111-111111111111','Gushi sintético','sushi2','18-23','5511111111111','pix-sushi-public',25,20,5,true),
  ('22222222-2222-4222-8222-222222222222','Coronel sintético','coronel-gastrobar','18-23','5522222222222','pix-coronel-public',35,30,7,false);

insert into public.categorias (id,restaurante_id,nome,ordem,ativo) values
  ('11111111-1111-4111-8111-111111111101','11111111-1111-4111-8111-111111111111','Sushi',1,true),
  ('22222222-2222-4222-8222-222222222201','22222222-2222-4222-8222-222222222222','Lanches',1,true);

insert into public.produtos
  (id,restaurante_id,categoria_id,nome,descricao,preco,promocao_percentual,emoji,imagem_path,disponivel,ativo,is_combo)
values
  ('11111111-1111-4111-8111-111111111102','11111111-1111-4111-8111-111111111111','11111111-1111-4111-8111-111111111101','Hot roll','Gushi',25,0,'🍣',null,true,true,false),
  ('22222222-2222-4222-8222-222222222202','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222201','Burger simples','Coronel',29.9,0,'🍔',null,true,true,false),
  ('22222222-2222-4222-8222-222222222203','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222201','Combo teste','Coronel',45,0,'🍔',null,true,true,true),
  ('22222222-2222-4222-8222-222222222204','22222222-2222-4222-8222-222222222222','11111111-1111-4111-8111-111111111101','Categoria estrangeira','Deve ser excluído',10,0,'⚠️',null,true,true,false),
  ('22222222-2222-4222-8222-222222222205','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222201','Produto pausado','Inativo',10,0,'⏸️',null,true,false,false);

insert into public.grupos_adicionais (id,restaurante_id,nome,descricao,ativo) values
  ('11111111-1111-4111-8111-111111111103','11111111-1111-4111-8111-111111111111','Molhos Gushi','Escolha',true),
  ('22222222-2222-4222-8222-222222222206','22222222-2222-4222-8222-222222222222','Ponto da carne','Obrigatório',true),
  ('22222222-2222-4222-8222-222222222207','22222222-2222-4222-8222-222222222222','Grupo pausado','Inativo',false);

insert into public.adicionais
  (id,restaurante_id,grupo_id,nome,descricao,preco,ativo,disponivel)
values
  ('11111111-1111-4111-8111-111111111104','11111111-1111-4111-8111-111111111111','11111111-1111-4111-8111-111111111103','Tarê','Molho',0,true,true),
  ('22222222-2222-4222-8222-222222222208','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222206','Ao ponto','Carne',0,true,true),
  ('22222222-2222-4222-8222-222222222209','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222207','Grupo pausado','Inativo',0,true,true);

insert into public.produto_grupos_adicionais
  (produto_id,grupo_id,obrigatorio,minimo,maximo,restaurante_id)
values
  ('11111111-1111-4111-8111-111111111102','11111111-1111-4111-8111-111111111103',false,0,2,'11111111-1111-4111-8111-111111111111'),
  ('22222222-2222-4222-8222-222222222202','22222222-2222-4222-8222-222222222206',true,1,1,'22222222-2222-4222-8222-222222222222'),
  ('22222222-2222-4222-8222-222222222202','11111111-1111-4111-8111-111111111103',false,0,1,'22222222-2222-4222-8222-222222222222');

insert into public.taxas_entrega (id,restaurante_id,bairro,valor,ativo) values
  ('22222222-2222-4222-8222-222222222210','22222222-2222-4222-8222-222222222222','Centro',5,true),
  ('11111111-1111-4111-8111-111111111105','11111111-1111-4111-8111-111111111111','Centro',3,true);

insert into public.cupons (id,restaurante_id,codigo,percentual,ativo,valido_ate) values
  ('22222222-2222-4222-8222-222222222211','22222222-2222-4222-8222-222222222222','CORONEL10',10,true,now() + interval '1 day'),
  ('22222222-2222-4222-8222-222222222212','22222222-2222-4222-8222-222222222222','INATIVO',15,false,null),
  ('11111111-1111-4111-8111-111111111106','11111111-1111-4111-8111-111111111111','SUSHI10',10,true,null);

insert into public.combo_itens (id,restaurante_id,combo_produto_id,produto_id,quantidade,ordem) values
  ('22222222-2222-4222-8222-222222222213','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222203','22222222-2222-4222-8222-222222222202',1,1),
  ('22222222-2222-4222-8222-222222222214','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222203','11111111-1111-4111-8111-111111111102',1,2);

insert into public.prato_dia_dias (id,restaurante_id,produto_id,dia_semana) values
  ('22222222-2222-4222-8222-222222222215','22222222-2222-4222-8222-222222222222','22222222-2222-4222-8222-222222222202',5),
  ('22222222-2222-4222-8222-222222222216','22222222-2222-4222-8222-222222222222','11111111-1111-4111-8111-111111111102',6);
