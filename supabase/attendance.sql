-- ============================================================
--  청연 출석 (시간표 · 출석 · 보강) · Supabase 스키마 (2026-12-23)
--  실행 위치: Supabase 대시보드 → SQL Editor → New query → 붙여넣고 Run
--  students.sql 을 먼저 실행해 두어야 함 (반 · 학생 명단을 같이 씀)
--  (다시 실행해도 안전하도록 작성됨. 지금 있는 표는 건드리지 않음)
--
--  선생님만 읽고 씀. 학생 출석은 공개되지 않음.
-- ============================================================

-- 반 시간표 한 줄. 시간표가 바뀌면 옛 줄은 until 로 닫고 새 줄을 넣음 (지난 기록이 안 바뀜)
--   dow: 0 일 ~ 6 토 · skip: 이 시간에 안 오는 학생 id 목록
create table if not exists public.att_slots (
  id          uuid primary key default gen_random_uuid(),
  owner       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  class_id    uuid not null references public.classes (id) on delete cascade,
  dow         int  not null check (dow between 0 and 6),
  label       text not null default '정규' check (length(trim(label)) between 1 and 12),
  t1          text not null default '',
  t2          text not null default '',
  skip        jsonb not null default '[]'::jsonb,
  since       date not null,
  until       date,
  created_at  timestamptz not null default now()
);

-- 수업 하루. kind: plan(시간표대로) · add(더한 수업) · off(쉬는 날) / done: 출석을 다 적음
create table if not exists public.att_days (
  id          uuid primary key default gen_random_uuid(),
  owner       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  class_id    uuid not null references public.classes (id) on delete cascade,
  date        date not null,
  label       text not null,
  kind        text not null default 'plan' check (kind in ('plan','add','off')),
  done        boolean not null default false,
  t1          text not null default '',
  t2          text not null default '',
  unique (class_id, date, label)
);

-- 학생 한 명의 하루. state: o 출석 · l 지각 · x 결석 / fill: '' 아직 · 영상 · 보강 · 안 함
--   반이나 학생을 명단에서 지워도 이름과 함께 기록은 남음
create table if not exists public.att_marks (
  id            uuid primary key default gen_random_uuid(),
  owner         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  student_id    uuid references public.students (id) on delete set null,
  student_name  text not null,
  class_id      uuid references public.classes (id) on delete set null,
  class_name    text not null default '',
  date          date not null,
  label         text not null,
  state         text not null default 'o' check (state in ('o','l','x')),
  why           text not null default '',
  fill          text not null default '' check (fill in ('','영상','보강','안 함')),
  fill_date     date,
  memo          text not null default '',
  updated_at    timestamptz not null default now(),
  unique (student_id, class_id, date, label)
);
create index if not exists att_marks_class_date on public.att_marks (class_id, date);

alter table public.att_slots enable row level security;
alter table public.att_days  enable row level security;
alter table public.att_marks enable row level security;

drop policy if exists "owner manages att slots" on public.att_slots;
create policy "owner manages att slots" on public.att_slots
  for all to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
drop policy if exists "owner manages att days" on public.att_days;
create policy "owner manages att days" on public.att_days
  for all to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
drop policy if exists "owner manages att marks" on public.att_marks;
create policy "owner manages att marks" on public.att_marks
  for all to authenticated using (owner = auth.uid()) with check (owner = auth.uid());

revoke all on public.att_slots, public.att_days, public.att_marks from anon;
grant select, insert, update, delete on public.att_slots, public.att_days, public.att_marks to authenticated;
