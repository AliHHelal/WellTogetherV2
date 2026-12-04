// Seed the read-only catalogues (exercises, foods) into Firestore. Safe to re-run (upserts by id).
//
//   node scripts/seed.mjs            (against the emulator: set the *_EMULATOR_HOST variables first)
//
// Also bumps catalogMeta/version so the app can refresh its cache with ONE read instead of re-reading
// every document (matters on the Spark plan's 50k reads/day).
import { readFileSync } from 'node:fs';
import { db, confirmReal, PROJECT_ID } from './_admin.mjs';
import { FieldValue } from 'firebase-admin/firestore';

const load = (name) => JSON.parse(readFileSync(new URL(`../seed-data/${name}.json`, import.meta.url), 'utf8'));
const sets = { exercises: load('exercises'), foods: load('foods') };

await confirmReal('write catalogue data');

for (const [collection, items] of Object.entries(sets)) {
  const batch = db.batch();
  for (const { id, ...data } of items) batch.set(db.collection(collection).doc(id), data);
  await batch.commit();
  console.log(`✅ ${collection}: ${items.length} documents`);
}
const version = Date.now();
await db.doc('catalogMeta/version').set({ version, updatedAt: FieldValue.serverTimestamp() });
console.log(`✅ catalogMeta/version = ${version} on ${PROJECT_ID}`);
