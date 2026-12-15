'use strict';

const { createClient } = require('@supabase/supabase-js');

require('dotenv').config();

const APPLY = process.argv.includes('--apply');

async function main() {
  const supabaseUrl = process.env.SUPABASE_URL;
  const supabaseServiceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !supabaseServiceRoleKey) throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be configured');

  const sql = `
create table if not exists public.partner_verifications (
  partner_id uuid primary key references partner_users (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'underReview', 'approved', 'rejected', 'resubmissionRequired')),
  payload jsonb not null default '{}'::jsonb,
  review_notes text,
  submitted_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_partner_verifications_status on public.partner_verifications (status);
alter table public.partner_verifications enable row level security;

insert into storage.buckets (id, name, public)
values ('partner-documents', 'partner-documents', false)
on conflict (id) do nothing;`;

  if (!APPLY) {
    console.log('[DRY RUN] Pass --apply to execute. SQL:');
    console.log(sql);
    return;
  }

  const supabase = createClient(supabaseUrl, supabaseServiceRoleKey, { auth: { persistSession: false } });
  const { data, error } = await supabase.rpc('exec_sql', { sql });
  if (error) {
    console.error('RPC exec_sql failed:', error.message);
    console.error('Run this SQL manually in Supabase SQL editor:');
    console.error(sql);
    process.exit(1);
  }
  console.log('Partner verification migration applied.', data ?? '');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
