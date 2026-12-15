'use strict';
// Additive-only migration: adds partner profile columns to partner_users.
// Dry run by default; pass --apply to execute.
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });

const token = process.env.SUPABASE_ACCESS_TOKEN;
const ref = 'rmsrzsceuvbykcvoapet';
const APPLY = process.argv.includes('--apply');

const DDL = `
alter table partner_users add column if not exists profile jsonb not null default '{}'::jsonb;
`;

async function q(query) {
  const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ query }),
  });
  const text = await res.text();
  let json;
  try { json = JSON.parse(text); } catch (_) { json = text; }
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${text.slice(0, 500)}`);
  return json;
}

async function main() {
  if (!token || !token.startsWith('sbp_')) {
    console.error('SUPABASE_ACCESS_TOKEN missing/invalid');
    process.exit(1);
  }
  const existing = await q("select column_name from information_schema.columns where table_schema='public' and table_name='partner_users' and column_name='profile'");
  if (Array.isArray(existing) && existing.length > 0) { console.log('profile column already exists. Nothing to do.'); return; }
  console.log('--- DDL to apply ---'); console.log(DDL); console.log('--- end ---');
  if (!APPLY) { console.log('DRY RUN. Re-run with --apply.'); return; }
  await q(DDL);
  console.log('APPLIED.');
}
main().catch((e) => { console.error('FAILED:', e.message); process.exit(1); });
