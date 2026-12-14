-- ==============================================================================
-- SCHEMA DO BANCO DE DADOS - PA2 / ACHANARUA (SUPABASE POSTGRESQL)
-- ==============================================================================

-- 1. TABELA DE PERFIS DE USUÁRIOS (Clientes e Vendedores)
create table if not exists public.profiles (
  id uuid references auth.users on delete cascade primary key,
  name text not null,
  email text not null,
  user_type text not null check (user_type in ('client', 'vendor')),
  phone text,
  trade_name text,
  bio text,
  pix_key text,
  pix_key_type text,
  reference_point text,
  latitude double precision,
  longitude double precision,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Habilita Row Level Security (RLS)
alter table public.profiles enable row level security;

-- Políticas de acesso para Profiles
drop policy if exists "Perfis são visíveis para qualquer pessoa" on public.profiles;
drop policy if exists "Perfis são visíveis para qualquer usuário autenticado" on public.profiles;
create policy "Perfis são visíveis para qualquer pessoa"
  on public.profiles for select
  using (true);

drop policy if exists "Usuários podem atualizar apenas seu próprio perfil" on public.profiles;
create policy "Usuários podem atualizar apenas seu próprio perfil"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id);

drop policy if exists "Usuários podem criar seu próprio perfil" on public.profiles;
create policy "Usuários podem criar seu próprio perfil"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);


-- 2. TABELA DE POSTAGENS / PRODUTOS DO FEED
create table if not exists public.posts (
  id uuid default gen_random_uuid() primary key,
  vendor_id uuid references public.profiles(id) on delete cascade not null,
  vendor_name text,
  vendor_trade_name text,
  vendor_phone text,
  vendor_reference_point text,
  vendor_pix_key text,
  title text not null,
  description text not null,
  price numeric(10, 2) not null check (price > 0),
  image_url text,
  category text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.posts enable row level security;

-- Políticas de acesso para Posts
drop policy if exists "Qualquer pessoa pode ver as postagens" on public.posts;
drop policy if exists "Qualquer pessoa autenticada pode ver as postagens" on public.posts;
create policy "Qualquer pessoa pode ver as postagens"
  on public.posts for select
  using (true);

drop policy if exists "Permitir criacao de postagens" on public.posts;
drop policy if exists "Vendedores podem criar postagens" on public.posts;
create policy "Permitir criacao de postagens"
  on public.posts for insert
  with check (true);

drop policy if exists "Vendedores podem editar/deletar suas próprias postagens" on public.posts;
drop policy if exists "Vendedores podem editar suas próprias postagens" on public.posts;
create policy "Vendedores podem editar suas próprias postagens"
  on public.posts for update
  to authenticated
  using (auth.uid() = vendor_id or auth.uid()::text = vendor_id::text)
  with check (auth.uid() = vendor_id or auth.uid()::text = vendor_id::text);

drop policy if exists "Vendedores podem deletar suas próprias postagens" on public.posts;
create policy "Vendedores podem deletar suas próprias postagens"
  on public.posts for delete
  to authenticated
  using (auth.uid() = vendor_id or auth.uid()::text = vendor_id::text);


-- 3. TABELA DE CURTIDAS (Onda 2)
create table if not exists public.likes (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  post_id uuid references public.posts(id) on delete cascade not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique (user_id, post_id)
);

alter table public.likes enable row level security;

drop policy if exists "Visualização de curtidas pública para autenticados" on public.likes;
create policy "Visualização de curtidas pública para autenticados"
  on public.likes for select to authenticated using (true);

drop policy if exists "Usuários podem curtir postagens" on public.likes;
create policy "Usuários podem curtir postagens"
  on public.likes for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Usuários podem descurtir" on public.likes;
create policy "Usuários podem descurtir"
  on public.likes for delete to authenticated using (auth.uid() = user_id);


-- 4. TABELA DE MENSAGENS DO CHAT (Onda 2 - Realtime)
create table if not exists public.chat_messages (
  id uuid default gen_random_uuid() primary key,
  sender_id uuid references public.profiles(id) on delete cascade not null,
  receiver_id uuid references public.profiles(id) on delete cascade not null,
  content text not null,
  is_read boolean default false not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Garantir coluna is_read para tabelas já existentes
alter table public.chat_messages add column if not exists is_read boolean default false not null;

alter table public.chat_messages enable row level security;

drop policy if exists "Usuários podem ver mensagens em que são remetente ou destinatário" on public.chat_messages;
create policy "Usuários podem ver mensagens em que são remetente ou destinatário"
  on public.chat_messages for select
  to authenticated
  using (auth.uid() = sender_id or auth.uid() = receiver_id);

drop policy if exists "Usuários podem enviar mensagens" on public.chat_messages;
create policy "Usuários podem enviar mensagens"
  on public.chat_messages for insert
  to authenticated
  with check (auth.uid() = sender_id);

drop policy if exists "Usuários podem atualizar status de leitura das mensagens recebidas" on public.chat_messages;
create policy "Usuários podem atualizar status de leitura das mensagens recebidas"
  on public.chat_messages for update
  to authenticated
  using (auth.uid() = receiver_id)
  with check (auth.uid() = receiver_id);


-- 5. TABELA DE COMENTÁRIOS DE POSTAGENS (Onda 3)
create table if not exists public.comments (
  id uuid default gen_random_uuid() primary key,
  post_id uuid references public.posts(id) on delete cascade not null,
  user_id uuid references public.profiles(id) on delete cascade not null,
  user_name text not null,
  user_trade_name text,
  content text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.comments enable row level security;

drop policy if exists "Qualquer pessoa pode ler comentários" on public.comments;
create policy "Qualquer pessoa pode ler comentários"
  on public.comments for select
  using (true);

drop policy if exists "Usuários podem adicionar comentários" on public.comments;
create policy "Usuários podem adicionar comentários"
  on public.comments for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Usuários podem excluir seus próprios comentários" on public.comments;
create policy "Usuários podem excluir seus próprios comentários"
  on public.comments for delete
  to authenticated
  using (auth.uid() = user_id);


-- Realtime habilitado nas tabelas de chat e comentários
do $$
begin
  if not exists (
    select 1 from pg_publication_tables 
    where pubname = 'supabase_realtime' 
      and schemaname = 'public' 
      and tablename = 'chat_messages'
  ) then
    alter publication supabase_realtime add table public.chat_messages;
  end if;

  if not exists (
    select 1 from pg_publication_tables 
    where pubname = 'supabase_realtime' 
      and schemaname = 'public' 
      and tablename = 'comments'
  ) then
    alter publication supabase_realtime add table public.comments;
  end if;
end $$;


-- ==============================================================================
-- 6. TRIGGER AUTOMÁTICO DE CRIAÇÃO DE PERFIS (auth.users -> public.profiles)
-- ==============================================================================
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (
    id, name, email, user_type, phone, trade_name, bio,
    pix_key, pix_key_type, reference_point, latitude, longitude
  )
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)),
    new.email,
    coalesce(new.raw_user_meta_data->>'user_type', 'client'),
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'trade_name',
    new.raw_user_meta_data->>'bio',
    new.raw_user_meta_data->>'pix_key',
    new.raw_user_meta_data->>'pix_key_type',
    new.raw_user_meta_data->>'reference_point',
    (new.raw_user_meta_data->>'latitude')::double precision,
    (new.raw_user_meta_data->>'longitude')::double precision
  )
  on conflict (id) do update set
    name = excluded.name,
    user_type = excluded.user_type,
    phone = excluded.phone,
    trade_name = excluded.trade_name,
    bio = excluded.bio,
    pix_key = excluded.pix_key,
    pix_key_type = excluded.pix_key_type,
    reference_point = excluded.reference_point,
    latitude = excluded.latitude,
    longitude = excluded.longitude;
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();


-- ==============================================================================
-- 7. TABELA DE NOTIFICAÇÕES (Onda 4 - Descoberta & Alertas)
-- ==============================================================================
create table if not exists public.notifications (
  id text primary key,
  user_id uuid references public.profiles(id) on delete cascade,
  title text not null,
  message text not null,
  type text default 'new_post' not null,
  post_id text,
  vendor_id text,
  is_read boolean default false not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.notifications enable row level security;

drop policy if exists "Usuários podem ver suas próprias notificações ou globais" on public.notifications;
create policy "Usuários podem ver suas próprias notificações ou globais"
  on public.notifications for select
  to authenticated
  using (user_id is null or auth.uid() = user_id);

drop policy if exists "Qualquer pessoa autenticada pode criar notificações" on public.notifications;
create policy "Qualquer pessoa autenticada pode criar notificações"
  on public.notifications for insert
  to authenticated
  with check (true);

drop policy if exists "Usuários podem atualizar status de leitura das suas notificações" on public.notifications;
create policy "Usuários podem atualizar status de leitura das suas notificações"
  on public.notifications for update
  to authenticated
  using (user_id is null or auth.uid() = user_id);


-- ==============================================================================
-- 8. TABELA DE SEGUIDORES (Onda 5 - Seguir / Deixar de seguir vendedor)
-- ==============================================================================
create table if not exists public.follows (
  id uuid default gen_random_uuid() primary key,
  follower_id text not null,
  vendor_id text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique (follower_id, vendor_id)
);

alter table public.follows enable row level security;

drop policy if exists "Qualquer pessoa pode ver seguidores" on public.follows;
create policy "Qualquer pessoa pode ver seguidores"
  on public.follows for select
  using (true);

drop policy if exists "Usuários podem seguir vendedores" on public.follows;
create policy "Usuários podem seguir vendedores"
  on public.follows for insert
  with check (true);

drop policy if exists "Usuários podem deixar de seguir vendedores" on public.follows;
create policy "Usuários podem deixar de seguir vendedores"
  on public.follows for delete
  using (true);


-- ==============================================================================
-- 9. TABELA DE MODERAÇÃO E DENÚNCIAS (Onda 5 - Denunciar postagem / perfil)
-- ==============================================================================
create table if not exists public.reports (
  id text primary key,
  reporter_id uuid references public.profiles(id) on delete cascade not null,
  target_type text not null check (target_type in ('post', 'vendor')),
  target_id text not null,
  target_title text not null,
  reason text not null,
  description text,
  status text default 'pending' not null check (status in ('pending', 'reviewed', 'resolved', 'dismissed')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.reports enable row level security;

drop policy if exists "Usuários podem criar denúncias" on public.reports;
create policy "Usuários podem criar denúncias"
  on public.reports for insert
  to authenticated
  with check (auth.uid() = reporter_id);

drop policy if exists "Usuários podem ver apenas suas próprias denúncias" on public.reports;
create policy "Usuários podem ver apenas suas próprias denúncias"
  on public.reports for select
  to authenticated
  using (auth.uid() = reporter_id);
