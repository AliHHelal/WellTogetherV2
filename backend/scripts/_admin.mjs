// Shared Admin SDK bootstrap for the local admin scripts.
//
// Credentials: this repo NEVER contains them. Use ONE of:
//   a) Emulator (no credentials):   set FIRESTORE_EMULATOR_HOST=127.0.0.1:8085 and FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
//   b) Your own Google login:        gcloud auth application-default login
//   c) A service-account JSON kept OUTSIDE git:  export GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { createInterface } from 'node:readline/promises';

export const PROJECT_ID = process.env.GCLOUD_PROJECT || process.env.FIREBASE_PROJECT_ID || 'welltogether-e7f3f';
export const usingEmulator = Boolean(process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST);

initializeApp({ projectId: PROJECT_ID, ...(usingEmulator ? {} : { credential: applicationDefault() }) });

export const auth = getAuth();
export const db = getFirestore();

/** Saves the role as an Auth claim (this is what counts) and copies it to the two profile documents for display. */
export async function setRole(user, role) {
  const isStaff = role !== 'member';
  await auth.setCustomUserClaims(user.uid, isStaff ? { role } : null);
  const fields = { users: 'role', publicProfiles: 'staffRole' };
  for (const [collection, field] of Object.entries(fields)) {
    const ref = db.doc(`${collection}/${user.uid}`);
    if ((await ref.get()).exists) await ref.update({ [field]: isStaff ? role : FieldValue.delete() });
  }
}

/** Lets a coach or advisor see one member. The rules check the role and this document. */
export async function assign(staff, member) {
  const staffRole = (await auth.getUser(staff.uid)).customClaims?.role;
  if (staffRole !== 'fitnessCoach' && staffRole !== 'advisor') {
    throw new Error(`${staff.email} has role "${staffRole ?? 'member'}". Run set-role.mjs first (fitnessCoach or advisor).`);
  }
  const profile = await db.doc(`publicProfiles/${staff.uid}`).get();
  await db.doc(`assignments/${staff.uid}_${member.uid}`).set({
    staffUid: staff.uid, memberUid: member.uid, staffRole,
    staffName: profile.data()?.displayName ?? (staffRole === 'advisor' ? 'Your advisor' : 'Your coach'),
    createdAt: FieldValue.serverTimestamp(),
  });
  return staffRole;
}

/** Ask before touching the real project. Pass --yes to skip (CI-style). */
export async function confirmReal(action) {
  if (usingEmulator || process.argv.includes('--yes')) return;
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  const answer = await rl.question(`⚠️  This will ${action} on the REAL project "${PROJECT_ID}". Type the project id to continue: `);
  rl.close();
  if (answer.trim() !== PROJECT_ID) { console.log('Cancelled.'); process.exit(1); }
}
