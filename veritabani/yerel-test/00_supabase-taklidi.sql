-- YALNIZCA YEREL TEST İÇİN — Supabase'te ÇALIŞTIRMAYIN.
-- Düz bir PostgreSQL 16'da Supabase'in auth, storage ve anon/authenticated rollerini taklit eder;
-- böylece veritabani/01..09 dosyaları Supabase hesabı olmadan denenebilir (README → Veritabanı kurulumu).

do $$ begin create role anon nologin; exception when duplicate_object then null; end $$; do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
create schema extensions; create extension if not exists pgcrypto with schema extensions; grant usage on schema extensions to anon, authenticated;
create schema auth;
create table auth.users (id uuid primary key default extensions.gen_random_uuid(), raw_user_meta_data jsonb, encrypted_password text, updated_at timestamptz); create table auth.sessions (id serial primary key, user_id uuid);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated; grant execute on function auth.uid() to anon, authenticated;
create schema storage;
create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects (id uuid primary key default extensions.gen_random_uuid(), bucket_id text, name text);
create function storage.foldername(name text) returns text[] language sql immutable as $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'),1)-1] $$;
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated; grant select, insert, delete on storage.objects to anon, authenticated;
