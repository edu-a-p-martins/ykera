-- Ykera: esquema inicial (aprovado)
-- Aplique no projeto Supabase (SQL Editor ou `supabase db push`).

-- Perfis (dados não sensíveis)
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text not null,
  curso text not null,
  periodo int not null check (periodo between 1 and 20),
  papel text not null generated always as
    (case when periodo <= 4 then 'caloura' else 'veterana' end) stored,
  cotista boolean not null default false,
  moradora_comunidade boolean not null default false,
  experiencia_laboral boolean not null default false,
  maternidade boolean not null default false,
  created_at timestamptz not null default now()
);

-- Telefone isolado (privacidade)
create table public.private_contacts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  telefone text not null
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  caloura_id uuid not null references public.profiles(id),
  veterana_id uuid not null references public.profiles(id),
  message_count int not null default 0,
  phone_revealed boolean not null default false,
  created_at timestamptz not null default now(),
  unique (caloura_id, veterana_id),
  check (caloura_id <> veterana_id)
);

create table public.messages (
  id bigint generated always as identity primary key,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (length(trim(body)) > 0),
  created_at timestamptz not null default now()
);
create index on public.messages (conversation_id, created_at);

-- Match de mentoria: mesmo curso + sobreposição de experiências
create view public.mentor_matches with (security_invoker = true) as
select c.id as caloura_id, v.id as veterana_id, c.curso,
  (c.cotista and v.cotista)::int
  + (c.moradora_comunidade and v.moradora_comunidade)::int
  + (c.experiencia_laboral and v.experiencia_laboral)::int
  + (c.maternidade and v.maternidade)::int as score
from public.profiles c
join public.profiles v on v.curso = c.curso
where c.papel = 'caloura' and v.papel = 'veterana';

-- Regra: a caloura nunca toma a iniciativa
create function public.enforce_message_rules() returns trigger
language plpgsql security definer set search_path = public as $$
declare conv public.conversations;
begin
  select * into conv from conversations where id = new.conversation_id;
  if new.sender_id not in (conv.caloura_id, conv.veterana_id) then
    raise exception 'Você não participa desta conversa';
  end if;
  if new.sender_id = conv.caloura_id and not exists (
    select 1 from messages
    where conversation_id = conv.id and sender_id = conv.veterana_id
  ) then
    raise exception 'A veterana precisa enviar a primeira mensagem';
  end if;
  return new;
end $$;

create trigger trg_messages_rules before insert on public.messages
for each row execute function public.enforce_message_rules();

-- Contagem e revelação automática do telefone (patamar: 25 mensagens)
create function public.count_message() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update conversations
  set message_count = message_count + 1,
      phone_revealed = phone_revealed or (message_count + 1 >= 25)
  where id = new.conversation_id;
  return new;
end $$;

create trigger trg_messages_count after insert on public.messages
for each row execute function public.count_message();

-- Telefone da outra participante, somente após a revelação
create function public.get_contact_phone(p_conversation uuid) returns text
language sql security definer set search_path = public as $$
  select pc.telefone
  from conversations c
  join private_contacts pc on pc.user_id =
    case when auth.uid() = c.caloura_id then c.veterana_id else c.caloura_id end
  where c.id = p_conversation
    and c.phone_revealed
    and auth.uid() in (c.caloura_id, c.veterana_id);
$$;

-- RLS
alter table public.profiles enable row level security;
alter table public.private_contacts enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;

create policy "perfis visíveis para autenticadas" on public.profiles
  for select to authenticated using (true);
create policy "gerenciar o próprio perfil" on public.profiles
  for all to authenticated using (id = auth.uid()) with check (id = auth.uid());

create policy "telefone: inserir o próprio" on public.private_contacts
  for insert to authenticated with check (user_id = auth.uid());
create policy "telefone: atualizar o próprio" on public.private_contacts
  for update to authenticated using (user_id = auth.uid());
-- sem policy de SELECT: a leitura só ocorre via get_contact_phone

create policy "ver minhas conversas" on public.conversations
  for select to authenticated
  using (auth.uid() in (caloura_id, veterana_id));

-- Somente a veterana cria a primeira conversa, com uma caloura
create policy "veterana inicia a conversa" on public.conversations
  for insert to authenticated
  with check (
    veterana_id = auth.uid()
    and exists (select 1 from public.profiles p
                where p.id = auth.uid() and p.papel = 'veterana')
    and exists (select 1 from public.profiles p
                where p.id = caloura_id and p.papel = 'caloura')
  );

create policy "ver mensagens das minhas conversas" on public.messages
  for select to authenticated using (exists (
    select 1 from public.conversations c where c.id = conversation_id
    and auth.uid() in (c.caloura_id, c.veterana_id)));
create policy "enviar como eu mesma" on public.messages
  for insert to authenticated with check (sender_id = auth.uid());

-- Realtime
alter publication supabase_realtime add table public.messages, public.conversations;
