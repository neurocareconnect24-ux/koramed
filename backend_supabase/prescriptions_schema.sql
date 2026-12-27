-- Schéma Supabase / PostgreSQL pour le module e-Ordonnance KoraMed

create table if not exists public.prescriptions (
  id uuid primary key,
  short_code text not null unique,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  doctor_name text not null,
  doctor_specialty text default '',
  doctor_license_number text default '',
  clinic_name text default '',
  patient_name text not null,
  patient_age text default '',
  signature_hash text not null,
  global_status text not null default 'active'
    check (global_status in ('active', 'partially_dispensed', 'completed', 'expired'))
);

create index if not exists idx_prescriptions_short_code on public.prescriptions (short_code);

create table if not exists public.prescription_items (
  id uuid primary key,
  prescription_id uuid not null references public.prescriptions(id) on delete cascade,
  medication_name text not null,
  dosage text default '',
  instructions text default '',
  quantity integer not null default 1 check (quantity > 0),
  status text not null default 'pending'
    check (status in ('pending', 'dispensed')),
  dispensed_at timestamptz,
  dispensed_by_pharmacy text
);

create index if not exists idx_prescription_items_prescription_id on public.prescription_items (prescription_id);
