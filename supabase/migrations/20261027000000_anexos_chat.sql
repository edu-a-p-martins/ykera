-- Ykera: anexos no chat (imagem, áudio, arquivo) — aprovado
-- Aplique no SQL Editor do Supabase, depois da migration inicial.

alter table public.messages
  add column tipo text not null default 'texto'
    check (tipo in ('texto', 'imagem', 'audio', 'arquivo')),
  add column anexo_path text,
  add column anexo_nome text,
  add column anexo_mime text,
  add column anexo_bytes int check (anexo_bytes <= 10485760),
  add column anexo_duracao_ms int,
  alter column body drop not null;

alter table public.messages drop constraint messages_body_check;
alter table public.messages add constraint messages_conteudo_check check (
  (tipo = 'texto' and body is not null and length(trim(body)) > 0)
  or (tipo <> 'texto' and anexo_path is not null)
);

-- Bucket privado, limite de 10 MB por arquivo
insert into storage.buckets (id, name, public, file_size_limit)
values ('chat-anexos', 'chat-anexos', false, 10485760);

-- Caminho do arquivo: <conversation_id>/<nome>
create policy "participantes enviam anexos" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'chat-anexos' and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[1]
        and auth.uid() in (c.caloura_id, c.veterana_id)));

create policy "participantes leem anexos" on storage.objects
  for select to authenticated using (
    bucket_id = 'chat-anexos' and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[1]
        and auth.uid() in (c.caloura_id, c.veterana_id)));
