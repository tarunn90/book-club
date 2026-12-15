-- Chairman Tarun's Literature Committee — Supabase schema
-- Run this whole file once in: Supabase Dashboard → SQL Editor → New query.
-- Safe to re-run (uses IF NOT EXISTS / DROP POLICY IF EXISTS).

create extension if not exists "pgcrypto";

-- 1) Proposed meeting dates ---------------------------------------------------
create table if not exists public.meeting_dates (
  id            uuid primary key default gen_random_uuid(),
  proposed_for  timestamptz not null unique,
  proposed_by   text not null check (char_length(proposed_by) between 1 and 40),
  selected      boolean not null default false,  -- host flips this to pick the date and close voting
  created_at    timestamptz not null default now()
);

-- For databases created before "selected" existed (no-op otherwise)
alter table public.meeting_dates add column if not exists selected boolean not null default false;

-- At most one date can be selected
create unique index if not exists meeting_dates_one_selected
  on public.meeting_dates (selected) where selected;

-- 2) Availability: one row per (date, member) ---------------------------------
create table if not exists public.availability (
  id           uuid primary key default gen_random_uuid(),
  date_id      uuid not null references public.meeting_dates(id) on delete cascade,
  member_name  text not null check (char_length(member_name) between 1 and 40),
  available    boolean not null default true,
  updated_at   timestamptz not null default now(),
  unique (date_id, member_name)
);

-- 3) Nominated books -----------------------------------------------------------
create table if not exists public.books (
  id            uuid primary key default gen_random_uuid(),
  title         text not null check (char_length(title)  between 1 and 150),
  author        text not null check (char_length(author) between 1 and 100),
  pitch         text not null default '' check (char_length(pitch) <= 600),
  nominated_by  text not null check (char_length(nominated_by) between 1 and 40),
  created_at    timestamptz not null default now()
);

-- Stop the same book being nominated twice (case-insensitive)
create unique index if not exists books_title_author_uniq
  on public.books (lower(title), lower(author));

-- One nomination per person (case-insensitive on the name they entered).
-- People change their pick by editing their own nomination (see the update
-- policy and column grants below), so no one ever needs a second row.
create unique index if not exists books_one_per_nominator
  on public.books (lower(trim(nominated_by)));

-- 4) Ranked-choice ballots: ONE per voter, ordered array of book IDs -----------
create table if not exists public.ballots (
  id          uuid primary key default gen_random_uuid(),
  voter_name  text not null unique check (char_length(voter_name) between 1 and 40),
  ranking     uuid[] not null default '{}',
  updated_at  timestamptz not null default now()
);

-- Row Level Security -----------------------------------------------------------
-- This is an honor-system app for friends (no logins), so the public "anon" key
-- may read, insert and update (except meeting dates, see below). The only thing
-- it can delete is a book nomination (so people can withdraw theirs).
--
-- MEETING DATES ARE HOST-ONLY: the anon key can READ meeting_dates but has no
-- INSERT policy, so the website cannot add dates. The host adds them in the
-- Supabase dashboard (Table Editor → meeting_dates → Insert row) or in the SQL
-- Editor, which bypass RLS. See "Adding meeting dates" in the README.
alter table public.meeting_dates enable row level security;
alter table public.availability  enable row level security;
alter table public.books         enable row level security;
alter table public.ballots       enable row level security;

drop policy if exists "dates read"    on public.meeting_dates;
drop policy if exists "dates insert"  on public.meeting_dates;  -- removes the old public insert rule on re-run
create policy "dates read"   on public.meeting_dates for select to anon using (true);

drop policy if exists "avail read"    on public.availability;
drop policy if exists "avail insert"  on public.availability;
drop policy if exists "avail update"  on public.availability;
create policy "avail read"   on public.availability for select to anon using (true);
-- Availability voting closes as soon as the host marks a date as selected.
create policy "avail insert" on public.availability for insert to anon
  with check (not exists (select 1 from public.meeting_dates where selected));
create policy "avail update" on public.availability for update to anon
  using (not exists (select 1 from public.meeting_dates where selected))
  with check (not exists (select 1 from public.meeting_dates where selected));

drop policy if exists "books read"    on public.books;
drop policy if exists "books insert"  on public.books;
drop policy if exists "books update"  on public.books;
drop policy if exists "books delete"  on public.books;
create policy "books read"   on public.books for select to anon using (true);
create policy "books insert" on public.books for insert to anon with check (true);
create policy "books update" on public.books for update to anon using (true) with check (true);
create policy "books delete" on public.books for delete to anon using (true);
grant delete on public.books to anon;

-- The public key may edit a nomination's content but never who nominated it.
revoke update on public.books from anon;
grant update (title, author, pitch) on public.books to anon;

drop policy if exists "ballots read"   on public.ballots;
drop policy if exists "ballots insert" on public.ballots;
drop policy if exists "ballots update" on public.ballots;
create policy "ballots read"   on public.ballots for select to anon using (true);
create policy "ballots insert" on public.ballots for insert to anon with check (true);
create policy "ballots update" on public.ballots for update to anon using (true) with check (true);
