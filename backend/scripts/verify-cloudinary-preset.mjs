// Checks that your UNSIGNED Cloudinary preset really enforces the restrictions the app relies on.
//
//   node scripts/verify-cloudinary-preset.mjs
//
// Reads the cloud name + preset from ../../WellTogether/Config/Cloudinary.plist (or CLOUDINARY_CLOUD_NAME /
// CLOUDINARY_UPLOAD_PRESET). It needs NO API key or secret: it makes the same unsigned requests an attacker could.
//
// It uploads a few tiny test images. At the end it prints their public_ids so you can delete them
// in the Cloudinary Media Library (an unsigned client cannot delete anything).
import { readFileSync } from 'node:fs';

function readPlist(key) {
  try {
    const xml = readFileSync(new URL('../../WellTogether/Config/Cloudinary.plist', import.meta.url), 'utf8');
    return xml.match(new RegExp(`<key>${key}</key>\\s*<string>([^<]*)</string>`))?.[1]?.trim();
  } catch { return undefined; }
}
const CLOUD = process.env.CLOUDINARY_CLOUD_NAME || readPlist('CloudName');
const PRESET = process.env.CLOUDINARY_UPLOAD_PRESET || readPlist('UploadPreset');
if (!CLOUD || !PRESET) { console.error('Missing cloud name / preset. Fill in WellTogether/Config/Cloudinary.plist.'); process.exit(2); }

const URL_ = `https://api.cloudinary.com/v1_1/${CLOUD}/image/upload`;
const fixture = (name) => readFileSync(new URL(`../tests/fixtures/${name}`, import.meta.url));
const created = [];
const results = [];

async function upload({ file, filename, type, extra = {}, preset = PRESET }) {
  const form = new FormData();
  form.set('upload_preset', preset);
  for (const [k, v] of Object.entries(extra)) form.set(k, v);
  form.set('file', new Blob([file], { type }), filename);
  const res = await fetch(URL_, { method: 'POST', body: form });
  const json = await res.json().catch(() => ({}));
  if (res.ok && json.public_id) created.push(json.public_id);
  return { ok: res.ok, status: res.status, json, message: json?.error?.message };
}
const report = (name, pass, detail) => { results.push(pass); console.log(`${pass ? '✅ PASS' : '❌ FAIL'}  ${name}${detail ? `\n         ${detail}` : ''}`); };
const info = (name, detail) => console.log(`ℹ️  INFO  ${name}\n         ${detail}`);

console.log(`Cloud: ${CLOUD}   Preset: ${PRESET}\n`);

// 1. The happy path
const good = await upload({ file: fixture('valid-small.jpg'), filename: 'avatar.jpg', type: 'image/jpeg' });
report('valid JPEG is accepted', good.ok, good.ok ? `public_id=${good.json.public_id}` : `status ${good.status}: ${good.message} (is the preset UNSIGNED and does it exist?)`);
if (good.ok) {
  report('response URL is https and on YOUR cloud', good.json.secure_url?.startsWith(`https://res.cloudinary.com/${CLOUD}/`), good.json.secure_url);
  const delivered = await fetch(good.json.secure_url, { method: 'HEAD' });
  report('uploaded image is deliverable', delivered.ok, `HTTP ${delivered.status}`);
  const folder = good.json.asset_folder ?? (good.json.public_id.includes('/') ? good.json.public_id.split('/').slice(0, -1).join('/') : '');
  info('folder applied by the preset', folder ? `asset folder: "${folder}"` : 'none reported — check the Asset folder field in the preset (the public_id stays random either way)');
}

// 2. Incoming transformation (size cap)
const big = await upload({ file: fixture('big-2400x1800.jpg'), filename: 'big.jpg', type: 'image/jpeg' });
if (big.ok) {
  const longest = Math.max(big.json.width, big.json.height);
  report('large image is resized by the preset (longest edge ≤ 1024)', longest <= 1024, `stored as ${big.json.width}×${big.json.height}`);
} else report('large image upload works', false, `status ${big.status}: ${big.message}`);

// 3. Disallowed formats / content must be rejected
const png = await upload({ file: fixture('sample.png'), filename: 'x.png', type: 'image/png' });
report('PNG is rejected (preset allows JPG only)', !png.ok, png.ok ? 'ACCEPTED — add allowed_formats = jpg to the preset' : `${png.status}: ${png.message}`);
const svg = await upload({ file: fixture('sample.svg'), filename: 'x.svg', type: 'image/svg+xml' });
report('SVG is rejected', !svg.ok, svg.ok ? 'ACCEPTED — SVG can carry scripts; restrict allowed_formats' : `${svg.status}: ${svg.message}`);
const fake = await upload({ file: fixture('not-an-image.jpg'), filename: 'x.jpg', type: 'image/jpeg' });
report('text file renamed .jpg is rejected', !fake.ok, fake.ok ? 'ACCEPTED' : `${fake.status}: ${fake.message}`);

// 4. Abuse attempts that unsigned uploads must not allow
const ow = await upload({ file: fixture('valid-small.jpg'), filename: 'a.jpg', type: 'image/jpeg', extra: { public_id: 'wt-verify-overwrite', overwrite: 'true' } });
report('client cannot request overwrite', !ow.ok || ow.json.overwritten !== true, ow.ok ? 'accepted but not overwritten (ignored)' : `${ow.status}: ${ow.message}`);
const tr = await upload({ file: fixture('valid-small.jpg'), filename: 'a.jpg', type: 'image/jpeg', extra: { transformation: 'w_5000' } });
report('client cannot inject its own transformation', !tr.ok, tr.ok ? 'ACCEPTED' : `${tr.status}: ${tr.message}`);
const fo = await upload({ file: fixture('valid-small.jpg'), filename: 'a.jpg', type: 'image/jpeg', extra: { folder: 'attacker-chosen-folder' } });
if (fo.ok) {
  const inside = fo.json.public_id.startsWith('attacker-chosen-folder');
  info('client-supplied folder', inside
    ? 'The client CAN choose the folder (public_id starts with it). Folder is NOT a security boundary here — ownership is enforced by Firestore rules instead.'
    : `The preset's folder wins (public_id=${fo.json.public_id}).`);
}

console.log(`\n${results.filter(Boolean).length}/${results.length} checks passed.`);
if (created.length) {
  console.log('\nTest assets created — delete them in the Cloudinary Media Library (Assets → search → delete):');
  for (const id of created) console.log('  •', id);
}
process.exit(results.every(Boolean) ? 0 : 1);
