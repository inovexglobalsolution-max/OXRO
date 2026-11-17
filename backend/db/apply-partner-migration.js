'use strict';
// Additive-only migration: creates partner_users if it does not exist.
// Touches nothing else. Run without flags for a dry run; with --apply to execute.
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });

const token = process.env.SUPABASE_ACCESS_TOKEN;
const ref = 'rmsrzsceuvbykcvoapet';
const APPLY = process.argv.includes('--apply');

const DDL = `
create table if not exists partner_users (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  email text not null unique,
  restaurant_name text not null default '',
  phone text not null default '',
  city text not null default '',
  email_verified_at timestamptz,
  status text not null default 'active' check (status in ('active', 'disabled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_partner_users_email on partner_users (email);
alter table partner_users enable row level security;
`;

async function q(query) {
  const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ query }),
  });
  const text = await res.text();
  let json;
  try {
    json = JSON.parse(text);
  } catch (_) {
    json = text;
  }
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${text.slice(0, 500)}`);
  return json;
}

async function main() {
  if (!token || !token.startsWith('sbp_')) {
    console.error('SUPABASE_ACCESS_TOKEN missing/invalid');
    process.exit(1);
  }

  const existing = await q(
    "select table_name from information_schema.tables where table_schema='public' and table_name='partner_users'",
  );
  const exists = Array.isArray(existing) && existing.length > 0;
  console.log('partner_users exists:', exists);

  if (exists) {
    console.log('Nothing to do.');
    return;
  }

  console.log('--- DDL to apply (creates ONLY partner_users) ---');
  console.log(DDL);
  console.log('--- end DDL ---');

  if (!APPLY) {
    console.log('DRY RUN: no changes made. Re-run with --apply to execute.');
    return;
  }

  await q(DDL);
  const check = await q('select count(*) as partner_users from partner_users');
  console.log('APPLIED. partner_users rows:', JSON.stringify(check[0]));
}

main().catch((e) => {
  console.error('FAILED:', e.message);
  process.exit(1);
});
