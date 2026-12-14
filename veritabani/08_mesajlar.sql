-- =====================================================================
-- KEDİPEDİA — Özel mesajlar (paylaşan kişiye ulaşmak için) ve engelleme
-- Supabase > SQL Editor > bu kodun TAMAMINI yapıştır > Run
-- Bir kez çalıştırman yeterli; ikinci kez çalıştırmak da sorun çıkarmaz.
-- Mesajları sadece gönderen ve alan kişi görebilir. Kimse başkasının mesajını okuyamaz.
-- =====================================================================

create table if not exists public.messages (
  id          bigint generated always as identity primary key,
  sender_id   uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  receiver_id uuid not null references public.profiles (id) on delete cascade,
  body        text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at  timestamptz not null default now(),
  read_at     timestamptz,
  check (sender_id <> receiver_id)
);
create index if not exists messages_receiver_idx on public.messages (receiver_id, read_at);
create index if not exists messages_pair_idx on public.messages (sender_id, receiver_id, id desc);

create table if not exists public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- Engel var mı? (iki yönden de bakar; mesaj gönderirken kontrol edilir)
create or replace function public.is_blocked(a uuid, b uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks
                 where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a));
$$;
revoke execute on function public.is_blocked(uuid, uuid) from public, anon;
grant execute on function public.is_blocked(uuid, uuid) to authenticated;

-- Kötüye kullanıma karşı: 10 dakikada en fazla 30 mesaj
create or replace function public.limit_messages()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.messages
      where sender_id = new.sender_id and created_at > now() - interval '10 minutes') >= 30 then
    raise exception 'Çok hızlı mesaj gönderiyorsun, biraz bekleyip tekrar dene.';
  end if;
  return new;
end $$;
drop trigger if exists messages_rate on public.messages;
create trigger messages_rate before insert on public.messages
  for each row execute function public.limit_messages();

alter table public.messages enable row level security;
alter table public.blocks enable row level security;

drop policy if exists "kendi mesajlarini gor" on public.messages;
create policy "kendi mesajlarini gor" on public.messages for select to authenticated
  using ((select auth.uid()) in (sender_id, receiver_id));
drop policy if exists "mesaj gonder" on public.messages;
create policy "mesaj gonder" on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and not public.is_blocked(sender_id, receiver_id));
drop policy if exists "okundu isaretle" on public.messages;
create policy "okundu isaretle" on public.messages for update to authenticated
  using (receiver_id = (select auth.uid())) with check (receiver_id = (select auth.uid()));

drop policy if exists "kendi engellerini gor" on public.blocks;
create policy "kendi engellerini gor" on public.blocks for select to authenticated using (blocker_id = (select auth.uid()));
drop policy if exists "engelle" on public.blocks;
create policy "engelle" on public.blocks for insert to authenticated with check (blocker_id = (select auth.uid()));
drop policy if exists "engeli kaldir" on public.blocks;
create policy "engeli kaldir" on public.blocks for delete to authenticated using (blocker_id = (select auth.uid()));

revoke all on public.messages, public.blocks from anon;
grant select, insert on public.messages to authenticated;
grant update (read_at) on public.messages to authenticated;
grant select, insert, delete on public.blocks to authenticated;
