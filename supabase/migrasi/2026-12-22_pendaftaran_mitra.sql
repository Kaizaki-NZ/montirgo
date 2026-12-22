-- Pendaftaran mitra: dokumen, bukti keahlian, kuis, dan verifikasi admin.
--
-- Untuk proyek Supabase yang SUDAH memakai schema.sql versi sebelumnya (dan
-- migrasi 2026-12-22_chat.sql). Proyek baru cukup memakai schema.sql + seed.sql.
-- Aman dijalankan ulang dan tidak menghapus data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama persis dengan yang ada di schema.sql (bagian 7.1 dan 14) dan
-- seed.sql (bagian 8 dan 9).

-- 7.1 Mitra menerima order. Atomik: bila dua mitra menekan "Terima" hampir
--     bersamaan, UPDATE kedua menunggu yang pertama selesai lalu tidak
--     menemukan order 'searching' lagi, jadi hanya satu yang menang.
create or replace function public.accept_order(p_order_id uuid)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_mitra    public.profiles%rowtype;
  v_order    public.orders%rowtype;
  v_ringan   boolean;
  v_hari_ini integer;
begin
  select * into v_mitra from public.profiles where id = auth.uid();
  if not found or v_mitra.role <> 'partner' or v_mitra.verification_status <> 'verified' then
    raise exception 'Akun mitra belum terverifikasi.' using errcode = '42501';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if not found then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;

  -- Tipe mitra harus cocok dengan jenis layanan.
  if (v_order.service_type = 'towing') <> (v_mitra.partner_type = 'towing') then
    raise exception 'Order ini bukan untuk tipe mitra kamu.' using errcode = '42501';
  end if;

  -- Masa percobaan: maksimal 3 order per hari, dan hanya layanan ringan.
  -- Derek tidak punya layanan ringan, jadi hanya terkena batas per hari.
  if v_mitra.is_probation then
    select is_light into v_ringan from public.service_catalog where id = v_order.package_id;
    if v_mitra.partner_type <> 'towing' and not coalesce(v_ringan, false) then
      raise exception 'Selama masa percobaan kamu hanya bisa menerima layanan ringan.'
        using errcode = '42501';
    end if;

    select count(*) into v_hari_ini from public.orders
    where partner_id = auth.uid()
      and accepted_at >= date_trunc('day', now() at time zone 'Asia/Jakarta') at time zone 'Asia/Jakarta';
    if v_hari_ini >= 3 then
      raise exception 'Batas 3 order per hari selama masa percobaan sudah tercapai.'
        using errcode = '42501';
    end if;
  end if;

  update public.orders
  set partner_id  = auth.uid(),
      status      = 'accepted',
      accepted_at = now()
  where id = p_order_id
    and status = 'searching'
    and (partner_id is null or partner_id = auth.uid())
    and search_expires_at > now()
  returning * into v_order;

  if not found then
    raise exception 'Order sudah diambil mitra lain.' using errcode = 'P0001';
  end if;
  return v_order;
end;
$$;

-- -----------------------------------------------------------------------------
-- 14. Pendaftaran mitra dan verifikasi admin (M6)
-- -----------------------------------------------------------------------------
-- Alur: Dokumen → Bukti Keahlian → Kuis → submit_application → admin
-- memutuskan lewat review_application. Status verifikasi tetap hanya ada di
-- profiles. Aplikasi tidak menulis langsung ke tabel di bawah: semua lewat
-- RPC, jadi skor kuis, status, dan catatan admin tidak bisa dipalsukan.

-- 14.1 Tabel --------------------------------------------------------------------

-- Satu pengajuan per mitra. NIK utuh TIDAK disimpan, hanya 4 digit terakhir.
create table if not exists public.partner_applications (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null unique references public.profiles (id) on delete cascade,
  nik_last4         text check (nik_last4 ~ '^[0-9]{4}$'),
  consent_version   text,                          -- persetujuan UU PDP
  consent_at        timestamptz,

  specialization    public.vehicle_type[] not null default '{}',
  experience_years  integer check (experience_years between 0 and 60),
  photo_code        text not null default          -- ditulis di kertas pada foto hasil kerja
    'MG-' || upper(substr(translate(gen_random_uuid()::text, '-01', ''), 1, 4)),
  tools             text[] not null default '{}',  -- montir: daftar alat yang dimiliki
  reference_name    text,                          -- montir: bengkel sebelumnya (opsional)
  reference_phone   text,
  business_name     text,                          -- bengkel
  business_address  text,
  business_lat      double precision,
  business_lng      double precision,
  mechanic_name     text,
  tow_type          text check (tow_type in ('flatbed', 'wheel_lift')),   -- derek
  tow_capacity_kg   integer check (tow_capacity_kg between 100 and 50000),

  quiz_passed       boolean not null default false,
  submitted_at      timestamptz,
  reviewer_id       uuid references public.profiles (id),
  review_note       text,
  reviewed_at       timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

-- Foto dokumen dan bukti keahlian. slot = urutan foto (foto hasil kerja 1–3).
create table if not exists public.partner_documents (
  id             uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.partner_applications (id) on delete cascade,
  doc_type       text not null,
  slot           integer not null default 1,
  storage_path   text not null unique,             -- bucket partner-docs
  is_verified    boolean,                          -- null = belum diperiksa, false = perlu diunggah ulang
  created_at     timestamptz not null default now(),
  unique (application_id, doc_type, slot),
  constraint partner_documents_jenis check (
    (doc_type in ('ktp', 'selfie_ktp', 'sim', 'stnk', 'kir', 'nib', 'certificate',
                  'toolkit', 'tow_truck_photo') and slot = 1)
    or (doc_type = 'work_photo' and slot between 1 and 3)
    or (doc_type = 'workshop_photo' and slot between 1 and 2))
);

-- Bank soal. Kunci jawaban (correct_index) tidak pernah dikirim ke aplikasi.
create table if not exists public.quiz_questions (
  id            serial primary key,
  scope         text not null check (scope in ('umum', 'motor', 'mobil', 'derek')),
  category      text not null check (category in ('mesin', 'kelistrikan', 'keselamatan')),
  question      text not null unique,
  options       jsonb not null check (jsonb_array_length(options) = 4),
  correct_index integer not null check (correct_index between 0 and 3),
  active        boolean not null default true
);

create table if not exists public.quiz_attempts (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.profiles (id) on delete cascade,
  question_ids    integer[] not null,
  option_order    integer[] not null,              -- urutan pilihan yang ditampilkan, 4 angka per soal
  answers         integer[],                       -- pilihan yang diketuk (0–3), null = kosong
  score           integer,
  total           integer not null default 15,
  category_scores jsonb,                           -- mis. {"mesin": 5, "kelistrikan": 4, "keselamatan": 3}
  passed          boolean,
  started_at      timestamptz not null default now(),
  finished_at     timestamptz
);

create index if not exists quiz_attempts_user_idx on public.quiz_attempts (user_id, started_at desc);

drop trigger if exists partner_applications_set_updated_at on public.partner_applications;
create trigger partner_applications_set_updated_at before update on public.partner_applications
  for each row execute function public.set_updated_at();

-- 14.2 Fungsi bantu ---------------------------------------------------------------

-- Pendaftaran hanya bisa diisi sebelum dikirim atau saat diminta revisi.
create or replace function public.can_edit_application()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'partner'
      and verification_status in ('draft', 'needs_revision')
  );
$$;

-- Pengajuan milik pengguna yang login (dibuat bila belum ada). Baris profil
-- dikunci supaya pengajuan tidak berubah saat sedang dikirim.
create or replace function public.editable_application()
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
begin
  perform 1 from public.profiles where id = auth.uid() for update;
  if not public.can_edit_application() then
    raise exception 'Pendaftaran tidak bisa diubah saat ini.' using errcode = '42501';
  end if;
  insert into public.partner_applications (user_id) values (auth.uid())
  on conflict (user_id) do nothing;
  select * into v_pengajuan from public.partner_applications where user_id = auth.uid();
  return v_pengajuan;
end;
$$;

-- Foto wajib per tipe mitra. Sama dengan DokumenMitra.wajib di aplikasi.
create or replace function public.required_documents(p_type public.partner_type)
returns table (doc_type text, slot integer)
language sql immutable set search_path = ''
as $$
  select d.doc_type, d.slot
  from (values
    ('montir',  'ktp', 1), ('montir',  'selfie_ktp', 1), ('montir', 'sim', 1), ('montir', 'stnk', 1),
    ('montir',  'work_photo', 1), ('montir', 'work_photo', 2), ('montir', 'work_photo', 3),
    ('montir',  'toolkit', 1),
    ('bengkel', 'ktp', 1), ('bengkel', 'selfie_ktp', 1),
    ('bengkel', 'workshop_photo', 1), ('bengkel', 'workshop_photo', 2),
    ('towing',  'ktp', 1), ('towing',  'selfie_ktp', 1), ('towing', 'sim', 1), ('towing', 'stnk', 1),
    ('towing',  'kir', 1), ('towing', 'tow_truck_photo', 1), ('towing', 'toolkit', 1)
  ) as d (tipe, doc_type, slot)
  where d.tipe = p_type::text;
$$;

-- Soal untuk aplikasi: tanpa kunci jawaban, pilihan sesuai urutan acak.
create or replace function public.quiz_payload(p_attempt public.quiz_attempts)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'attempt_id', p_attempt.id,
    'seconds_left', greatest(0, extract(epoch from
        p_attempt.started_at + interval '20 minutes' - now()))::integer,
    'questions', (
      select jsonb_agg(jsonb_build_object(
               'question', q.question,
               'options', (select jsonb_agg(q.options -> o.asli order by o.ke)
                           from unnest(p_attempt.option_order[(u.n - 1) * 4 + 1 : u.n * 4])
                                with ordinality as o (asli, ke))
             ) order by u.n)
      from unnest(p_attempt.question_ids) with ordinality as u (id, n)
      join public.quiz_questions q on q.id = u.id));
$$;

-- 14.3 RPC mitra ------------------------------------------------------------------

-- Menyimpan isian. Parameter null = tidak diubah, teks kosong = dikosongkan.
-- Tanpa parameter: hanya membuka (membuat) pengajuan.
create or replace function public.save_application(
  p_nik_last4        text default null,
  p_consent_version  text default null,
  p_specialization   public.vehicle_type[] default null,
  p_experience_years integer default null,
  p_tools            text[] default null,
  p_reference_name   text default null,
  p_reference_phone  text default null,
  p_business_name    text default null,
  p_business_address text default null,
  p_business_lat     double precision default null,
  p_business_lng     double precision default null,
  p_mechanic_name    text default null,
  p_tow_type         text default null,
  p_tow_capacity_kg  integer default null
)
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v public.partner_applications%rowtype;
begin
  v := public.editable_application();
  if p_nik_last4 is not null and p_nik_last4 !~ '^[0-9]{4}$' then
    raise exception 'Isi 4 digit terakhir NIK.' using errcode = '22023';
  end if;
  update public.partner_applications a
  set nik_last4        = coalesce(p_nik_last4, a.nik_last4),
      consent_version  = coalesce(p_consent_version, a.consent_version),
      consent_at       = case when p_consent_version is not null
                                and p_consent_version is distinct from a.consent_version
                              then now() else a.consent_at end,
      specialization   = coalesce(p_specialization, a.specialization),
      experience_years = coalesce(p_experience_years, a.experience_years),
      tools            = coalesce(p_tools, a.tools),
      reference_name   = nullif(trim(coalesce(p_reference_name, a.reference_name)), ''),
      reference_phone  = nullif(trim(coalesce(p_reference_phone, a.reference_phone)), ''),
      business_name    = nullif(trim(coalesce(p_business_name, a.business_name)), ''),
      business_address = nullif(trim(coalesce(p_business_address, a.business_address)), ''),
      business_lat     = coalesce(p_business_lat, a.business_lat),
      business_lng     = coalesce(p_business_lng, a.business_lng),
      mechanic_name    = nullif(trim(coalesce(p_mechanic_name, a.mechanic_name)), ''),
      tow_type         = coalesce(p_tow_type, a.tow_type),
      tow_capacity_kg  = coalesce(p_tow_capacity_kg, a.tow_capacity_kg)
  where a.id = v.id
  returning * into v;
  return v;
end;
$$;

-- Mencatat foto yang sudah diunggah ke folder sendiri. Mengembalikan path foto
-- lama yang digantikan (null bila tidak ada) supaya aplikasi menghapusnya.
create or replace function public.save_document(p_doc_type text, p_slot integer, p_path text)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
  v_lama      text;
begin
  v_pengajuan := public.editable_application();
  if p_path is null
     or p_path not like auth.uid()::text || '/' || replace(p_doc_type, '_', '\_') || '-%'
     or not exists (select 1 from storage.objects
                    where bucket_id = 'partner-docs' and name = p_path) then
    raise exception 'Foto belum terunggah. Coba unggah ulang.' using errcode = '22023';
  end if;

  select storage_path into v_lama from public.partner_documents
  where application_id = v_pengajuan.id and doc_type = p_doc_type and slot = p_slot;

  insert into public.partner_documents (application_id, doc_type, slot, storage_path)
  values (v_pengajuan.id, p_doc_type, p_slot, p_path)
  on conflict (application_id, doc_type, slot) do update
    set storage_path = excluded.storage_path, is_verified = null, created_at = now();
  return nullif(v_lama, p_path);
end;
$$;

-- Memulai kuis: 15 soal acak (5 per kategori) sesuai spesialisasi. Kuis yang
-- masih berjalan dilanjutkan, bukan diulang. Batas 20 menit, maksimal 3
-- percobaan, jeda 24 jam.
create or replace function public.start_quiz()
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
  v_percobaan public.quiz_attempts%rowtype;
  v_lingkup   text[];
  v_soal      integer[];
  v_urutan    integer[];
  v_jumlah    integer;
begin
  v_pengajuan := public.editable_application();
  if v_pengajuan.quiz_passed then
    raise exception 'Kamu sudah lulus kuis.' using errcode = '22023';
  end if;

  select * into v_percobaan from public.quiz_attempts
  where user_id = auth.uid() order by started_at desc limit 1;
  if found then
    if v_percobaan.finished_at is null
       and v_percobaan.started_at > now() - interval '20 minutes' then
      return public.quiz_payload(v_percobaan);
    end if;
    select count(*) into v_jumlah from public.quiz_attempts where user_id = auth.uid();
    if v_jumlah >= 3 then
      raise exception 'Kesempatan kuis sudah habis (3 percobaan).' using errcode = '22023';
    end if;
    if coalesce(v_percobaan.finished_at, v_percobaan.started_at) > now() - interval '24 hours' then
      raise exception 'Kuis bisa diulang 24 jam setelah percobaan terakhir.' using errcode = '22023';
    end if;
  end if;

  select array['umum', 'derek'] into v_lingkup
  from public.profiles where id = auth.uid() and partner_type = 'towing';
  if v_lingkup is null then
    if cardinality(v_pengajuan.specialization) = 0 then
      raise exception 'Lengkapi bukti keahlian dulu.' using errcode = '22023';
    end if;
    v_lingkup := array['umum'] || v_pengajuan.specialization::text[];
  end if;

  select array_agg(id order by random()) into v_soal
  from (select id, row_number() over (partition by category order by random()) as ke
        from public.quiz_questions where active and scope = any (v_lingkup)) s
  where ke <= 5;
  if coalesce(cardinality(v_soal), 0) <> 15 then
    raise exception 'Bank soal belum siap. Coba lagi nanti.' using errcode = '22023';
  end if;
  select array_agg(pilihan order by n, acak) into v_urutan
  from (select n, pilihan, random() as acak
        from generate_series(1, 15) n, generate_series(0, 3) pilihan) p;

  insert into public.quiz_attempts (user_id, question_ids, option_order)
  values (auth.uid(), v_soal, v_urutan)
  returning * into v_percobaan;
  return public.quiz_payload(v_percobaan);
end;
$$;

-- Menilai kuis di server. Lulus bila minimal 11 dari 15 benar. Toleransi 1
-- menit untuk koneksi lambat; lebih dari itu semua jawaban dianggap kosong.
-- Mengirim ulang (koneksi putus) mengembalikan hasil yang sama.
create or replace function public.submit_quiz(p_attempt_id uuid, p_answers integer[])
returns public.quiz_attempts
language plpgsql security definer set search_path = ''
as $$
declare
  v           public.quiz_attempts%rowtype;
  v_skor      integer;
  v_kategori  jsonb;
begin
  select * into v from public.quiz_attempts
  where id = p_attempt_id and user_id = auth.uid() for update;
  if not found then
    raise exception 'Kuis tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v.finished_at is not null then
    return v;
  end if;
  if v.started_at < now() - interval '21 minutes' then
    p_answers := null;
  end if;

  with nilai as (
    select q.category,
           coalesce(p_answers[u.n] between 0 and 3
                    and v.option_order[(u.n - 1) * 4 + p_answers[u.n] + 1] = q.correct_index,
                    false) as benar
    from unnest(v.question_ids) with ordinality as u (id, n)
    join public.quiz_questions q on q.id = u.id
  ), per_kategori as (
    select category, count(*) filter (where benar)::integer as benar from nilai group by category
  )
  select sum(benar), jsonb_object_agg(category, benar) into v_skor, v_kategori from per_kategori;

  update public.quiz_attempts
  set answers = p_answers, score = v_skor, category_scores = v_kategori,
      passed = v_skor >= 11, finished_at = now()
  where id = v.id
  returning * into v;

  if v.passed then
    update public.partner_applications set quiz_passed = true where user_id = auth.uid();
  end if;
  return v;
end;
$$;

-- Mengirim pengajuan ke admin setelah semua langkah lengkap.
create or replace function public.submit_application()
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v         public.partner_applications%rowtype;
  v_tipe    public.partner_type;
  v_lengkap boolean;
begin
  v := public.editable_application();
  select partner_type into v_tipe from public.profiles where id = auth.uid();

  if v.nik_last4 is null or v.consent_at is null then
    raise exception 'Lengkapi dokumen identitas dan persetujuan dulu.' using errcode = '22023';
  end if;
  if exists (
    select 1 from public.required_documents(v_tipe) w
    where not exists (select 1 from public.partner_documents d
                      where d.application_id = v.id and d.doc_type = w.doc_type and d.slot = w.slot)
  ) then
    raise exception 'Masih ada foto wajib yang belum diunggah.' using errcode = '22023';
  end if;
  if exists (select 1 from public.partner_documents
             where application_id = v.id and is_verified = false) then
    raise exception 'Unggah ulang foto yang diminta admin dulu.' using errcode = '22023';
  end if;
  v_lengkap := v.experience_years is not null and case v_tipe
    when 'montir'  then cardinality(v.specialization) > 0
    when 'bengkel' then cardinality(v.specialization) > 0 and v.business_name is not null
                        and v.business_address is not null and v.business_lat is not null
                        and v.business_lng is not null and v.mechanic_name is not null
    else v.tow_type is not null and v.tow_capacity_kg is not null
  end;
  if not v_lengkap then
    raise exception 'Lengkapi data bukti keahlian dulu.' using errcode = '22023';
  end if;
  if not v.quiz_passed then
    raise exception 'Selesaikan kuis dulu (minimal 11 dari 15 benar).' using errcode = '22023';
  end if;

  update public.partner_applications set submitted_at = now()
  where id = v.id returning * into v;
  update public.profiles set verification_status = 'pending_verification' where id = auth.uid();
  return v;
end;
$$;

-- Pengajuan yang ditolak boleh diulang setelah 7 hari. Hasil kuis tetap berlaku.
create or replace function public.restart_application()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles p
    join public.partner_applications a on a.user_id = p.id
    where p.id = auth.uid() and p.verification_status = 'rejected'
      and a.reviewed_at <= now() - interval '7 days'
  ) then
    raise exception 'Pendaftaran bisa diulang 7 hari setelah ditolak.' using errcode = '22023';
  end if;
  update public.profiles set verification_status = 'draft' where id = auth.uid();
  update public.partner_applications
  set review_note = null, reviewed_at = null, reviewer_id = null, submitted_at = null
  where user_id = auth.uid();
end;
$$;

-- 14.4 RPC admin ------------------------------------------------------------------

-- Keputusan admin: verified (masa percobaan), needs_revision (foto yang
-- ditandai harus diunggah ulang), atau rejected. File foto dihapus aplikasi
-- lewat Storage API setelah keputusan (SQL tidak bisa menghapus file).
create or replace function public.review_application(
  p_user_id        uuid,
  p_decision       public.verification_status,
  p_note           text default null,
  p_revise_doc_ids uuid[] default '{}'
)
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v         public.partner_applications%rowtype;
  v_mitra   public.profiles%rowtype;
  v_catatan text := nullif(trim(coalesce(p_note, '')), '');
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang bisa memeriksa pengajuan.' using errcode = '42501';
  end if;
  select * into v_mitra from public.profiles where id = p_user_id for update;
  select * into v from public.partner_applications where user_id = p_user_id;
  if v.id is null or v_mitra.verification_status is distinct from 'pending_verification' then
    raise exception 'Pengajuan ini sudah tidak menunggu verifikasi.' using errcode = '22023';
  end if;
  if p_decision is null or p_decision not in ('verified', 'needs_revision', 'rejected') then
    raise exception 'Keputusan tidak dikenal.' using errcode = '22023';
  end if;
  if p_decision <> 'verified' and v_catatan is null then
    raise exception 'Tulis catatan untuk mitra dulu.' using errcode = '22023';
  end if;

  update public.partner_documents
  set is_verified = case
        when p_decision = 'verified' then true
        when p_decision = 'needs_revision' then not (id = any (coalesce(p_revise_doc_ids, '{}')))
        else is_verified end
  where application_id = v.id;

  update public.partner_applications
  set reviewer_id = auth.uid(), review_note = v_catatan, reviewed_at = now()
  where id = v.id returning * into v;

  if p_decision = 'verified' then
    -- Belum memilih layanan (layar 41): isi layanan yang sesuai keahliannya,
    -- supaya mitra baru langsung bisa menerima order.
    if not exists (select 1 from public.partner_services where partner_id = p_user_id) then
      insert into public.partner_services (partner_id, catalog_id)
      select p_user_id, c.id from public.service_catalog c
      where c.is_active and case when v_mitra.partner_type = 'towing'
        then c.service_type = 'towing'
        else c.service_type <> 'towing' and c.is_light and c.vehicle_type = any (v.specialization) end;
      if v_mitra.partner_type <> 'towing' then
        update public.profiles set vehicle_types = v.specialization where id = p_user_id;
      end if;
    end if;
    update public.profiles
    set verification_status = 'verified', verified_at = now(), is_probation = true,
        -- Pelanggan mengenal bengkel dari nama bengkelnya, bukan nama pemilik.
        full_name = case when partner_type = 'bengkel' then v.business_name else full_name end
    where id = p_user_id;
  else
    update public.profiles set verification_status = p_decision where id = p_user_id;
  end if;
  return v;
end;
$$;

-- 14.5 Alat demo: mengulang pendaftaran akun contoh ---------------------------------
create or replace function public.demo_reset_application()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles p
    join public.partner_applications a on a.user_id = p.id
    where p.id = auth.uid() and p.is_demo and p.role = 'partner'
  ) then
    raise exception 'Hanya untuk akun demo pendaftaran mitra.' using errcode = '42501';
  end if;
  delete from public.quiz_attempts where user_id = auth.uid();
  delete from public.partner_applications where user_id = auth.uid();
  delete from public.partner_services where partner_id = auth.uid();
  update public.profiles
  set verification_status = 'draft', verified_at = null, is_probation = false, is_online = false
  where id = auth.uid();
end;
$$;

-- 14.6 RLS dan hak akses ------------------------------------------------------------

alter table public.partner_applications enable row level security;
alter table public.partner_documents    enable row level security;
alter table public.quiz_questions       enable row level security;
alter table public.quiz_attempts        enable row level security;

drop policy if exists "pengajuan: pemilik atau admin boleh baca" on public.partner_applications;
create policy "pengajuan: pemilik atau admin boleh baca"
  on public.partner_applications for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "dokumen mitra: pemilik atau admin boleh baca" on public.partner_documents;
create policy "dokumen mitra: pemilik atau admin boleh baca"
  on public.partner_documents for select to authenticated
  using (public.is_admin() or exists (
    select 1 from public.partner_applications a
    where a.id = application_id and a.user_id = auth.uid()));

drop policy if exists "dokumen mitra: admin menghapus setelah keputusan" on public.partner_documents;
create policy "dokumen mitra: admin menghapus setelah keputusan"
  on public.partner_documents for delete to authenticated
  using (public.is_admin());

drop policy if exists "soal kuis: hanya admin" on public.quiz_questions;
create policy "soal kuis: hanya admin"
  on public.quiz_questions for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "hasil kuis: pemilik atau admin boleh baca" on public.quiz_attempts;
create policy "hasil kuis: pemilik atau admin boleh baca"
  on public.quiz_attempts for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

revoke all on public.partner_applications, public.partner_documents,
              public.quiz_questions, public.quiz_attempts from anon, authenticated;
grant select on public.partner_applications, public.quiz_attempts to authenticated;
grant select, delete on public.partner_documents to authenticated;
grant select, insert, update, delete on public.quiz_questions to authenticated;
grant usage, select on sequence public.quiz_questions_id_seq to authenticated;
grant all on public.partner_applications, public.partner_documents,
             public.quiz_questions, public.quiz_attempts to service_role;
grant all on sequence public.quiz_questions_id_seq to service_role;

-- Fungsi bantu internal: hanya dipanggil fungsi server lain.
revoke execute on function
  public.editable_application(),
  public.required_documents(public.partner_type),
  public.quiz_payload(public.quiz_attempts)
from public, anon, authenticated;

revoke execute on function
  public.can_edit_application(),
  public.save_application(text, text, public.vehicle_type[], integer, text[], text, text, text, text,
                          double precision, double precision, text, text, integer),
  public.save_document(text, integer, text),
  public.start_quiz(),
  public.submit_quiz(uuid, integer[]),
  public.submit_application(),
  public.restart_application(),
  public.review_application(uuid, public.verification_status, text, uuid[]),
  public.demo_reset_application()
from public, anon;
grant execute on function
  public.can_edit_application(),
  public.save_application(text, text, public.vehicle_type[], integer, text[], text, text, text, text,
                          double precision, double precision, text, text, integer),
  public.save_document(text, integer, text),
  public.start_quiz(),
  public.submit_quiz(uuid, integer[]),
  public.submit_application(),
  public.restart_application(),
  public.review_application(uuid, public.verification_status, text, uuid[]),
  public.demo_reset_application()
to authenticated;

-- 14.7 Foto dokumen: bucket privat -------------------------------------------------
-- partner-docs → {user_id}/{doc_type}-{uuid}.jpg. Hanya pemilik dan admin yang
-- bisa membuka (signed URL 60 detik). Setelah dikirim, mitra tidak bisa lagi
-- menambah atau menghapus foto sampai admin memutuskan.
insert into storage.buckets (id, name, public)
values ('partner-docs', 'partner-docs', false)
on conflict (id) do nothing;

drop policy if exists "dokumen mitra: pemilik atau admin boleh lihat" on storage.objects;
create policy "dokumen mitra: pemilik atau admin boleh lihat"
  on storage.objects for select to authenticated
  using (bucket_id = 'partner-docs'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

drop policy if exists "dokumen mitra: unggah ke folder sendiri" on storage.objects;
create policy "dokumen mitra: unggah ke folder sendiri"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'partner-docs'
              and (storage.foldername(name))[1] = auth.uid()::text
              and public.can_edit_application());

drop policy if exists "dokumen mitra: pemilik atau admin menghapus" on storage.objects;
create policy "dokumen mitra: pemilik atau admin menghapus"
  on storage.objects for delete to authenticated
  using (bucket_id = 'partner-docs'
         and (public.is_admin()
              or ((storage.foldername(name))[1] = auth.uid()::text and public.can_edit_application())));

-- 14.8 Realtime: keputusan admin langsung sampai ke HP mitra --------------------------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'partner_applications') then
    alter publication supabase_realtime add table public.partner_applications;
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- 8. Bank soal kuis (40 soal contoh)
-- -----------------------------------------------------------------------------
-- 15 soal dari docs/research/2026-12-17-persyaratan-pendaftaran-mitra.md 6.3,
-- sisanya tambahan. BELUM ditinjau ahli: perlu diperiksa dosen/guru otomotif
-- sebelum dipakai sungguhan. Urutan pilihan diacak saat kuis dimulai.
insert into public.quiz_questions (scope, category, question, options, correct_index)
values
  -- Umum -----------------------------------------------------------------------
  ('umum', 'mesin', 'Fungsi utama busi pada mesin bensin adalah…',
   '["Memercikkan bunga api untuk membakar campuran udara dan bahan bakar", "Mengatur campuran udara dan bahan bakar", "Mengisi ulang aki", "Mendinginkan kepala silinder"]', 0),
  ('umum', 'mesin', 'Elektroda busi tampak hitam, basah, dan berkerak karbon. Penyebab paling umum adalah…',
   '["Campuran bahan bakar terlalu kurus", "Campuran bahan bakar terlalu kaya atau oli ikut terbakar", "Tegangan aki terlalu tinggi", "Tekanan ban kurang"]', 1),
  ('umum', 'mesin', 'Pada oli berkode SAE 10W-40, bagian "10W" menunjukkan…',
   '["Kandungan aditif 10%", "Interval ganti oli 10.000 km", "Tingkat kekentalan oli pada suhu dingin", "Kekentalan pada suhu kerja mesin"]', 2),
  ('umum', 'kelistrikan', 'Komponen yang menaikkan tegangan rendah menjadi tegangan tinggi untuk busi adalah…',
   '["Regulator", "Motor starter", "Sekring", "Koil pengapian"]', 3),
  ('umum', 'kelistrikan', 'Tegangan nominal aki pada mobil penumpang dan kebanyakan sepeda motor adalah…',
   '["12 volt", "6 volt", "24 volt", "220 volt"]', 0),
  ('umum', 'kelistrikan', 'Saat melepas aki, kabel mana yang dilepas lebih dulu?',
   '["Positif (+)", "Negatif (−)", "Keduanya bersamaan", "Bebas, tidak ada bedanya"]', 1),
  ('umum', 'kelistrikan', 'Sekring putus. Penggantinya sebaiknya…',
   '["Sekring dengan ampere lebih besar supaya tidak putus lagi", "Kawat tembaga", "Sekring dengan ampere yang sama, lalu dicari penyebab putusnya", "Disambung langsung tanpa sekring"]', 2),
  ('umum', 'keselamatan', 'Lampu indikator tekanan oli menyala saat mesin hidup. Tindakan yang benar adalah…',
   '["Lanjutkan perjalanan sampai bengkel terdekat", "Tambah putaran mesin agar tekanan naik", "Abaikan bila suara mesin masih normal", "Matikan mesin secepatnya, lalu periksa jumlah dan kebocoran oli"]', 3),
  ('umum', 'keselamatan', 'Mengapa tutup radiator tidak boleh dibuka saat mesin masih panas?',
   '["Cairan pendingin bertekanan dan panas bisa menyembur dan melukai", "Air radiator akan membeku", "Kipas radiator akan mati", "Termostat akan rusak"]', 0),
  ('umum', 'keselamatan', 'Kamu menangani kendaraan mogok di tepi jalan. Yang dilakukan lebih dulu adalah…',
   '["Langsung membuka kap mesin", "Menyalakan lampu hazard dan memasang segitiga pengaman", "Meminta pelanggan mengatur lalu lintas", "Mematikan semua lampu supaya aki hemat"]', 1),
  ('umum', 'keselamatan', 'Sebelum bekerja di bawah kendaraan yang didongkrak, kamu harus…',
   '["Memastikan mesin tetap hidup", "Cukup mengandalkan dongkrak", "Memasang penyangga (jack stand) dan mengganjal roda", "Membuka semua pintu"]', 2),
  -- Motor ----------------------------------------------------------------------
  ('motor', 'mesin', 'Pada motor matic (CVT), komponen yang meneruskan putaran dari puli depan ke puli belakang adalah…',
   '["Rantai keteng", "Kabel gas", "Kampas rem", "V-belt"]', 3),
  ('motor', 'mesin', 'Motor matic bergetar ("gredek") saat mulai berjalan. Yang paling dulu diperiksa adalah…',
   '["Kampas kopling sentrifugal dan mangkok kopling", "Lampu depan", "Saringan bensin", "Kaca spion"]', 0),
  ('motor', 'mesin', 'Rantai roda motor disetel terlalu kencang. Akibatnya…',
   '["Konsumsi bensin turun", "Gir dan rantai lebih cepat aus serta bantalan roda terbebani", "Rem lebih pakem", "Lampu lebih terang"]', 1),
  ('motor', 'mesin', 'Oli gardan pada motor matic berfungsi untuk…',
   '["Mendinginkan V-belt", "Melumasi piston", "Melumasi gigi reduksi akhir di roda belakang", "Menggerakkan rem"]', 2),
  ('motor', 'mesin', 'Motor sulit hidup dan kompresi mesin rendah. Penyebab yang mungkin adalah…',
   '["Tekanan ban kurang", "Kampas rem habis", "Bohlam lampu putus", "Ring piston aus atau klep tidak menutup rapat"]', 3),
  ('motor', 'kelistrikan', 'Tombol starter ditekan, terdengar bunyi "cetek-cetek" dan lampu meredup. Dugaan pertama adalah…',
   '["Aki lemah atau terminal aki kendur", "Bensin habis", "Oli mesin berlebih", "Ban kempis"]', 0),
  ('motor', 'kelistrikan', 'Aki motor masih baru tetapi sering tekor. Bagian yang perlu diperiksa adalah…',
   '["Saringan udara", "Sistem pengisian (spul dan kiprok)", "Kampas kopling", "Rantai roda"]', 1),
  ('motor', 'keselamatan', 'Setelah mengganti kampas rem cakram motor, sebelum motor dipakai kamu harus…',
   '["Melumasi piringan dengan oli", "Mengurangi minyak rem", "Menekan tuas rem berulang sampai terasa keras, lalu mencoba rem pelan-pelan", "Langsung mengembalikannya ke pelanggan"]', 2),
  ('motor', 'keselamatan', 'Setelah memasang kembali roda belakang motor, yang wajib dipastikan adalah…',
   '["Warna velg sama", "Bensin penuh", "Klakson berbunyi", "Mur as roda kencang sesuai spesifikasi dan rem berfungsi"]', 3),
  -- Mobil ----------------------------------------------------------------------
  ('mobil', 'mesin', 'Pedal rem terasa empuk dan harus diinjak dalam. Penyebab umum dan tindakannya adalah…',
   '["Ada udara di saluran rem, jadi dilakukan buang angin (bleeding)", "Ban kempis, jadi dipompa", "Aki lemah, jadi diisi ulang", "Oli mesin kurang, jadi ditambah"]', 0),
  ('mobil', 'mesin', 'Minyak rem DOT 3 atau DOT 4 perlu diganti berkala terutama karena…',
   '["Warnanya berubah", "Menyerap air sehingga titik didihnya turun", "Cepat menguap habis", "Membuat pedal terlalu keras"]', 1),
  ('mobil', 'mesin', 'Suhu mesin naik saat macet dan kipas radiator tidak berputar. Yang diperiksa adalah…',
   '["Kampas kopling", "Tekanan ban", "Motor kipas, relai, sekring, dan sensor suhunya", "Wiper"]', 2),
  ('mobil', 'mesin', 'Putaran mesin naik tetapi laju mobil manual tidak bertambah. Gejala ini menunjukkan…',
   '["Aki soak", "Busi terlalu panas", "Ban terlalu keras", "Kopling selip"]', 3),
  ('mobil', 'mesin', 'Setir bergetar hanya pada kecepatan tinggi. Pemeriksaan pertama yang tepat adalah…',
   '["Keseimbangan roda (balancing) dan kondisi ban", "Kampas kopling", "Saringan kabin", "Koil pengapian"]', 0),
  ('mobil', 'kelistrikan', 'Mobil injeksi brebet dan lampu "Check Engine" menyala. Langkah awal yang paling tepat adalah…',
   '["Langsung mengganti semua busi", "Membaca kode kerusakan dengan alat pemindai OBD", "Menguras tangki bensin", "Mengganti aki"]', 1),
  ('mobil', 'kelistrikan', 'Saat menjumper aki, ujung terakhir kabel hitam sebaiknya dipasang ke…',
   '["Terminal positif aki yang soak", "Terminal positif aki penolong", "Bagian logam mesin mobil mogok yang jauh dari aki", "Bodi mobil penolong yang dicat"]', 2),
  ('mobil', 'keselamatan', 'Tekanan angin ban mobil yang disarankan paling tepat dilihat pada…',
   '["Angka maksimum di dinding ban", "Perkiraan montir", "Ukuran velg", "Stiker pabrikan di pilar pintu atau buku pedoman pemilik"]', 3),
  ('mobil', 'keselamatan', 'Cara mengencangkan mur roda mobil yang benar adalah…',
   '["Menyilang bertahap sampai momen yang disarankan", "Berurutan searah jarum jam sekali kencang", "Cukup dengan tangan", "Hanya dua mur yang dikencangkan penuh"]', 0),
  -- Derek ----------------------------------------------------------------------
  ('derek', 'mesin', 'Mobil penggerak empat roda (AWD/4WD) yang mogok sebaiknya diangkut dengan…',
   '["Diderek dengan roda depan diangkat", "Derek gendong (flatbed) sehingga semua roda terangkat", "Ditarik dengan tali oleh mobil biasa", "Didorong manual"]', 1),
  ('derek', 'mesin', 'Mobil matic penggerak roda depan diderek jauh dengan roda depan tetap menggelinding. Risikonya…',
   '["Aki cepat penuh", "Rem belakang lebih pakem", "Transmisi rusak karena tidak terlumasi", "Tidak ada risiko"]', 2),
  ('derek', 'mesin', 'Sebelum mobil matic ditarik winch ke atas flatbed, posisi yang benar adalah…',
   '["Tuas di P dan rem parkir aktif", "Tuas di D", "Tuas di R", "Tuas di N dan rem parkir dilepas"]', 3),
  ('derek', 'mesin', 'Cara mengikat sepeda motor di atas truk derek yang benar adalah…',
   '["Diikat dari beberapa sisi sampai suspensi sedikit tertekan dan motor tegak", "Cukup memakai standar samping", "Diikat pada kaca spion", "Ditidurkan supaya tidak jatuh"]', 0),
  ('derek', 'kelistrikan', 'Mobil dengan rem parkir elektrik mogok karena aki habis. Supaya bisa dipindahkan…',
   '["Ditarik paksa sampai roda berputar", "Beri daya sementara (jumper) lalu lepaskan rem sesuai buku pedoman", "Kabel rem dipotong", "Ban dikempiskan"]', 1),
  ('derek', 'kelistrikan', 'Kamu diminta mengangkut mobil listrik atau hybrid yang mogok. Langkah yang benar adalah…',
   '["Membuka baterai tegangan tinggi", "Menderek dengan roda penggerak menggelinding", "Mengikuti panduan darurat pabrikan dan memakai flatbed", "Menyiram baterai dengan air"]', 2),
  ('derek', 'keselamatan', 'Berat kendaraan melebihi kapasitas truk derekmu. Tindakan yang benar adalah…',
   '["Tetap diangkut asal pelan", "Mengurangi angin ban truk", "Meminta pelanggan duduk di kabin mobilnya", "Menolak dan menyarankan truk dengan kapasitas yang cukup"]', 3),
  ('derek', 'keselamatan', 'Sling baja terlihat ada kawat yang putus. Kamu sebaiknya…',
   '["Tidak memakainya dan menggantinya", "Memakainya untuk kendaraan ringan saja", "Melilitnya dengan lakban", "Melumasinya lalu dipakai lagi"]', 0),
  ('derek', 'keselamatan', 'Saat winch menarik kendaraan, orang di sekitar harus…',
   '["Memegang kabel supaya lurus", "Menjauh dari garis tarikan kabel", "Berdiri di antara truk dan kendaraan", "Duduk di atas kap mesin"]', 1),
  ('derek', 'keselamatan', 'Setelah mobil berada di atas flatbed dan sebelum truk berjalan, yang wajib dilakukan adalah…',
   '["Membuka jendela mobil", "Menyalakan mesin mobil", "Mengikat roda dengan benar dan memeriksa ulang ikatannya", "Melepas aki mobil"]', 2),
  ('derek', 'keselamatan', 'Menaikkan mobil di bahu jalan pada malam hari. Perlengkapan yang wajib dipakai adalah…',
   '["Senter ponsel saja", "Payung", "Tidak perlu apa-apa bila cepat", "Lampu rotator, segitiga pengaman, dan rompi reflektif"]', 3)
on conflict (question) do nothing;


-- -----------------------------------------------------------------------------
-- 9. Contoh pengajuan mitra (Dedi Kurniawan) yang menunggu verifikasi
-- -----------------------------------------------------------------------------
-- Path "contoh/…" tidak punya file; aplikasi menampilkan gambar pengganti.
-- Akun ini ditandai is_demo supaya pendaftarannya bisa diulang saat demo.
update public.profiles set is_demo = true
where id = '00000000-0000-4000-a000-000000000005';

insert into public.partner_applications
  (user_id, nik_last4, consent_version, consent_at, specialization, experience_years, photo_code,
   tools, quiz_passed, submitted_at)
select id, '1234', 'v1.0', now() - interval '3 hours', '{motor}', 3, 'MG-7K42',
       '{kunci_ring_pas,obeng,kunci_busi,tang,pompa}', true, now() - interval '2 hours'
from public.profiles
where id = '00000000-0000-4000-a000-000000000005' and verification_status = 'pending_verification'
on conflict (user_id) do nothing;

insert into public.partner_documents (application_id, doc_type, slot, storage_path)
select a.id, d.doc_type, d.slot, 'contoh/' || d.doc_type || '-' || d.slot || '.jpg'
from public.partner_applications a
cross join public.required_documents('montir') d
where a.user_id = '00000000-0000-4000-a000-000000000005' and a.photo_code = 'MG-7K42'
on conflict do nothing;

insert into public.quiz_attempts
  (user_id, question_ids, option_order, answers, score, total, category_scores, passed, started_at, finished_at)
select a.user_id, '{}', '{}', '{}', 13, 15, '{"mesin": 5, "kelistrikan": 4, "keselamatan": 4}', true,
       now() - interval '150 minutes', now() - interval '135 minutes'
from public.partner_applications a
where a.user_id = '00000000-0000-4000-a000-000000000005' and a.photo_code = 'MG-7K42'
  and not exists (select 1 from public.quiz_attempts q where q.user_id = a.user_id);

-- Aplikasi (PostgREST) langsung mengenali tabel & fungsi baru.
notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
