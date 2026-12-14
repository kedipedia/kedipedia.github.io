-- =====================================================================
-- KEDİPEDİA — "Şifremi unuttum" (6 haneli kurtarma kodu) kurulumu
-- Supabase panelinde: SQL Editor → New query → bu kodun TAMAMINI yapıştır → Run
-- =====================================================================

-- Kurtarma kodları, sitenin erişemeyeceği gizli bir bölümde, şifrelenmiş olarak saklanır
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.recovery_codes (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  code_hash  text not null,
  created_at timestamptz not null default now()
);
create table if not exists private.reset_attempts (
  username text not null,
  at       timestamptz not null default now()
);
create index if not exists reset_attempts_idx on private.reset_attempts (username, at);

-- Giriş yapmış kullanıcı kendi kurtarma kodunu kaydeder (eskisi varsa yenisiyle değişir)
create or replace function public.set_recovery_code(code text)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Giriş yapmalısın.'; end if;
  if code !~ '^[0-9]{6}$' then raise exception 'Geçersiz kurtarma kodu.'; end if;
  insert into private.recovery_codes (user_id, code_hash)
  values (auth.uid(), extensions.crypt(code, extensions.gen_salt('bf')))
  on conflict (user_id) do update set code_hash = excluded.code_hash, created_at = now();
  return true;
end $$;

-- Giriş yapmış kullanıcının kurtarma kodu var mı?
create or replace function public.has_recovery_code()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.recovery_codes where user_id = auth.uid());
$$;

-- Kullanıcı adı + kurtarma kodu ile yeni şifre belirleme (giriş yapmadan çalışır)
-- Sonuç: 'ok' | 'wrong' (ad ya da kod yanlış) | 'locked' (bu hesap için çok deneme) | 'busy' (sitede çok deneme) | 'short' (şifre kısa) | 'error'
create or replace function public.reset_password_with_code(p_username text, p_code text, p_new_password text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  uid uuid; h text; uname text := lower(btrim(coalesce(p_username, '')));
  digits text := regexp_replace(coalesce(p_code, ''), '[^0-9]', '', 'g');
begin
  if char_length(coalesce(p_new_password, '')) < 8 or char_length(p_new_password) > 72 then return 'short'; end if;
  delete from private.reset_attempts where at < now() - interval '2 days';
  -- Bir hesap için 24 saatte en fazla 5 deneme; bütün site için saatte en fazla 100 deneme
  if (select count(*) from private.reset_attempts where username = uname and at > now() - interval '24 hours') >= 5 then
    return 'locked';
  end if;
  if (select count(*) from private.reset_attempts where at > now() - interval '1 hour') >= 100 then
    return 'busy';
  end if;
  insert into private.reset_attempts (username) values (uname);

  select p.id, r.code_hash into uid, h
  from public.profiles p join private.recovery_codes r on r.user_id = p.id
  where lower(p.username) = uname;
  if uid is null or extensions.crypt(digits, h) <> h then
    return 'wrong';
  end if;

  begin
    update auth.users
       set encrypted_password = extensions.crypt(p_new_password, extensions.gen_salt('bf')), updated_at = now()
     where id = uid;
  exception when others then
    return 'error';
  end;
  -- Diğer cihazlardaki açık oturumları kapat
  begin
    delete from auth.sessions where user_id = uid;
  exception when others then null;
  end;
  -- Kod tek kullanımlık: kullanıldıktan sonra silinir, kullanıcı yeni kod oluşturur
  delete from private.recovery_codes where user_id = uid;
  delete from private.reset_attempts where username = uname;
  return 'ok';
end $$;

-- Eski uzun kodlar artık geçersiz: herkes bir sonraki girişinde yeni 6 haneli kodunu alır
delete from private.recovery_codes where created_at < now();

revoke execute on function public.set_recovery_code(text) from public, anon;
revoke execute on function public.has_recovery_code() from public, anon;
revoke execute on function public.reset_password_with_code(text, text, text) from public;
grant execute on function public.set_recovery_code(text) to authenticated;
grant execute on function public.has_recovery_code() to authenticated;
grant execute on function public.reset_password_with_code(text, text, text) to anon, authenticated;

-- =====================================================================
-- YÖNETİCİ İÇİN: kurtarma kodunu da kaybetmiş bir kullanıcının şifresini elle değiştirmek
-- (KULLANICI_ADI ve YeniSifre yerine kendi değerlerini yazıp sadece bu satırı çalıştır):
--   update auth.users set encrypted_password = extensions.crypt('YeniSifre123', extensions.gen_salt('bf'))
--   where id = (select id from public.profiles where lower(username) = lower('KULLANICI_ADI'));
-- =====================================================================
