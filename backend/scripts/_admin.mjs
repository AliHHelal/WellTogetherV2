// Shared Admin SDK bootstrap for the local admin scripts.
//
// Credentials: this repo NEVER contains them. Use ONE of:
//   a) Emulator (no credentials):   set FIRESTORE_EMULATOR_HOST=127.0.0.1:8085 and FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
//   b) Your own Google login:        gcloud auth application-default login
//   c) A service-account JSON kept OUTSIDE git:  export GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createInterface } from 'node:readline/promises';

export const PROJECT_ID = process.env.GCLOUD_PROJECT || process.env.FIREBASE_PROJECT_ID || 'welltogether-e7f3f';
export const usingEmulator = Boolean(process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST);

initializeApp({ credential: usingEmulator ? undefined : applicationDefault(), projectId: PROJECT_ID });

export const auth = getAuth();
export const db = getFirestore();

/** Ask before touching the real project. Pass --yes to skip (CI-style). */
export async function confirmReal(action) {
  if (usingEmulator || process.argv.includes('--yes')) return;
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  const answer = await rl.question(`⚠️  This will ${action} on the REAL project "${PROJECT_ID}". Type the project id to continue: `);
  rl.close();
  if (answer.trim() !== PROJECT_ID) { console.log('Cancelled.'); process.exit(1); }
}
