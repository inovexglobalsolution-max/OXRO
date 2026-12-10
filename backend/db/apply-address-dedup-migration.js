'use strict';
// Safe migration: dedup address rows by normalized signature, then add
// address_signature + unique index. No auto-delete without --apply.
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });

const token = process.env.SUPABASE_ACCESS_TOKEN;
const ref = process.env.SUPABASE_PROJECT_REF || 'rmsrzsceuvbykcvoapet';
const APPLY = process.argv.includes('--apply');

function norm(v) {
  return String(v || '').trim().toLowerCase().replace(/\s+/g, ' ');
}
function sig(r) {
  return [norm(r.line), norm(r.city), String(r.pin || '').replace(/\D/g, ''), norm(r.state)].join('|');
}

const DDL = `
alter table addresses add column if not exists address_signature text;
alter table orders add column if not exists cash_amount_paise integer;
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

  const addresses = await q(`
    select a.id, a.customer_id, a.line, a.city, a.pin, a.state, a.created_at,
           c.default_address_id
    from addresses a
    left join customers c on c.customer_id = a.customer_id
    order by a.customer_id, a.created_at asc
  `);
  const rows = Array.isArray(addresses) ? addresses : [];
  const groups = new Map();
  for (const r of rows) {
    const key = `${r.customer_id}::${sig(r)}`;
    const list = groups.get(key) || [];
    list.push(r);
    groups.set(key, list);
  }
  const dups = [...groups.values()].filter((g) => g.length > 1);
  console.log('addresses:', rows.length, 'duplicate-groups:', dups.length);
  for (const g of dups) {
    const keep = g.find((r) => r.id === r.default_address_id) || g[0];
    const drop = g.filter((r) => r.id !== keep.id).map((r) => r.id);
    console.log('keep', keep.id, 'drop', drop);
  }

  console.log('--- DDL (additive) ---');
  console.log(DDL);
  console.log('--- end DDL ---');

  if (!APPLY) {
    console.log('DRY RUN: no changes made. Re-run with --apply to execute.');
    return;
  }

  await q(DDL);

  for (const g of dups) {
    const keep = g.find((r) => r.id === r.default_address_id) || g[0];
    for (const row of g) {
      if (row.id === keep.id) continue;
      // Preserve order history: rewrite snapshot id to the kept address.
      await q(`
        update orders
        set delivery_address_snapshot = jsonb_set(coalesce(delivery_address_snapshot,'{}'::jsonb), '{id}', to_jsonb('${keep.id}'::text), true)
        where customer_id = '${row.customer_id}'
          and delivery_address_snapshot ->> 'id' = '${row.id}'
      `);
      await q(`delete from addresses where customer_id='${row.customer_id}' and id='${row.id}'`);
    }
    if (keep.default_address_id !== keep.id) {
      await q(`update customers set default_address_id='${keep.id}', updated_at=now() where customer_id='${keep.customer_id}'`);
    }
  }

  // Backfill signatures and enforce uniqueness.
  const refreshed = await q(`select id, customer_id, line, city, pin, state from addresses`);
  for (const r of (Array.isArray(refreshed) ? refreshed : [])) {
    const s = sig(r).replace(/'/g, "''");
    await q(`update addresses set address_signature='${s}' where id='${String(r.id).replace(/'/g, "''")}' and customer_id='${String(r.customer_id).replace(/'/g, "''")}'`);
  }
  await q(`create unique index if not exists uq_addresses_customer_signature on addresses (customer_id, address_signature) where address_signature is not null and address_signature <> ''`);
  console.log('APPLIED.');
}

main().catch((e) => {
  console.error('FAILED:', e.message);
  process.exit(1);
});
