-- Ykera: Fancafé (fórum em tempo real + alerta automático da Jacy) — aprovado
-- Aplique no SQL Editor do Supabase, depois das migrations anteriores.

create table public.localidades (
  id smallint generated always as identity primary key,
  nome text not null unique
);
insert into public.localidades (nome) values
  ('Linha Amarela'), ('Fundão'), ('CT'), ('CCMN'), ('Méier');

create table public.fancafe_posts (
  id bigint generated always as identity primary key,
  autor_id uuid references public.profiles(id) on delete cascade,
  topico text not null check (topico in ('eventos', 'duvidas', 'alertas')),
  corpo text not null check (length(trim(corpo)) between 1 and 1000),
  localidade_id smallint references public.localidades(id),
  risco boolean not null default false,
  jacy boolean not null default false,
  fixado_ate timestamptz,
  created_at timestamptz not null default now(),
  check (not risco or (topico = 'alertas' and localidade_id is not null)),
  check (jacy or autor_id is not null)
);
create index on public.fancafe_posts (topico, created_at desc);
create index on public.fancafe_posts (localidade_id, created_at desc)
  where risco;

create table public.fancafe_respostas (
  id bigint generated always as identity primary key,
  post_id bigint not null references public.fancafe_posts(id) on delete cascade,
  autor_id uuid not null references public.profiles(id) on delete cascade,
  corpo text not null check (length(trim(corpo)) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index on public.fancafe_respostas (post_id, created_at);

-- Alertas dispensados por deslize, por usuária
create table public.fancafe_dispensados (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id bigint not null references public.fancafe_posts(id) on delete cascade,
  primary key (user_id, post_id)
);

-- Intervenção ativa da Jacy: 3 usuárias diferentes, mesma localidade, 30 min.
-- O alerta fica fixado por 3 h e não se repete enquanto houver um ativo.
create function public.jacy_verificar_risco() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  limite constant int := 3;
  janela constant interval := interval '30 minutes';
  duracao constant interval := interval '3 hours';
  qtd int;
  nome_local text;
begin
  if not new.risco or new.jacy then
    return new;
  end if;

  -- evita corrida entre relatos simultâneos na mesma localidade
  perform pg_advisory_xact_lock(new.localidade_id);

  select count(distinct autor_id) into qtd
  from fancafe_posts
  where risco and not jacy
    and localidade_id = new.localidade_id
    and created_at >= now() - janela;

  if qtd >= limite and not exists (
    select 1 from fancafe_posts
    where jacy and localidade_id = new.localidade_id and fixado_ate > now()
  ) then
    select nome into nome_local from localidades where id = new.localidade_id;
    insert into fancafe_posts
      (topico, corpo, localidade_id, risco, jacy, fixado_ate)
    values (
      'alertas',
      'Atenção: várias usuárias relataram situação de risco em ' || nome_local
        || ' nos últimos minutos. Redobre o cuidado, evite ficar sozinha e '
        || 'avise quem estiver por perto.',
      new.localidade_id, false, true, now() + duracao);
  end if;
  return new;
end $$;

create trigger trg_jacy_risco after insert on public.fancafe_posts
for each row execute function public.jacy_verificar_risco();

-- RLS
alter table public.localidades enable row level security;
alter table public.fancafe_posts enable row level security;
alter table public.fancafe_respostas enable row level security;
alter table public.fancafe_dispensados enable row level security;

create policy "ver localidades" on public.localidades
  for select to authenticated using (true);

create policy "ver posts" on public.fancafe_posts
  for select to authenticated using (true);
-- usuária não pode criar post da Jacy nem fixar post
create policy "criar o próprio post" on public.fancafe_posts
  for insert to authenticated
  with check (autor_id = auth.uid() and not jacy and fixado_ate is null);
create policy "apagar o próprio post" on public.fancafe_posts
  for delete to authenticated using (autor_id = auth.uid());

create policy "ver respostas" on public.fancafe_respostas
  for select to authenticated using (true);
create policy "responder como eu" on public.fancafe_respostas
  for insert to authenticated with check (autor_id = auth.uid());
create policy "apagar a própria resposta" on public.fancafe_respostas
  for delete to authenticated using (autor_id = auth.uid());

create policy "ver minhas dispensas" on public.fancafe_dispensados
  for select to authenticated using (user_id = auth.uid());
create policy "dispensar alerta" on public.fancafe_dispensados
  for insert to authenticated with check (user_id = auth.uid());
create policy "desfazer dispensa" on public.fancafe_dispensados
  for delete to authenticated using (user_id = auth.uid());

-- Realtime
alter publication supabase_realtime
  add table public.fancafe_posts, public.fancafe_respostas;
