// Firestore rules tests. Run with:  npm run test:rules   (starts the Firestore emulator for you)
import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Timestamp } from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-welltogether-rules',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

// helpers
const member = (uid, extra = {}) => env.authenticatedContext(uid, { email: `${uid}@test.dev`, ...extra }).firestore();
const withRole = (uid, role) => env.authenticatedContext(uid, { email: `${uid}@test.dev`, role }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const seed = (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));

const userDoc = (over = {}) => ({
  displayName: 'Ali', email: 'alice@test.dev', fitnessGoal: 'Stay active', experience: 'Beginner',
  weeklyTarget: 3, wellnessPriorities: ['Sleep'], onboardingComplete: true,
  createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...over,
});

// ───────────── users & roles ─────────────

test('user can create their own profile, not someone else’s', async () => {
  await assertSucceeds(setDoc(doc(member('alice'), 'users/alice'), userDoc()));
  await assertFails(setDoc(doc(member('alice'), 'users/bob'), userDoc({ email: 'bob@test.dev' })));
});

test('signed-out users get nothing', async () => {
  await assertFails(getDoc(doc(anon(), 'users/alice')));
  await assertFails(getDoc(doc(anon(), 'exercises/x')));
});

test('a user cannot write a role field (privilege escalation blocked)', async () => {
  await assertFails(setDoc(doc(member('alice'), 'users/alice'), userDoc({ role: 'admin' })));
  await seed((db) => setDoc(doc(db, 'users/alice'), { displayName: 'Ali', email: 'alice@test.dev', createdAt: Timestamp.now() }));
  await assertFails(updateDoc(doc(member('alice'), 'users/alice'), { role: 'admin' }));
});

test('email must match the signed-in account and cannot change', async () => {
  await assertFails(setDoc(doc(member('alice'), 'users/alice'), userDoc({ email: 'someone-else@test.dev' })));
  await seed((db) => setDoc(doc(db, 'users/alice'), { displayName: 'Ali', email: 'alice@test.dev', createdAt: Timestamp.now() }));
  await assertFails(updateDoc(doc(member('alice'), 'users/alice'), { email: 'x@test.dev' }));
});

test('users cannot read each other’s private docs; admin can read only the top-level user doc', async () => {
  await seed(async (db) => {
    await setDoc(doc(db, 'users/alice'), { displayName: 'Ali', email: 'alice@test.dev', createdAt: Timestamp.now() });
    await setDoc(doc(db, 'users/alice/checkIns/2026-11-27'), { waterML: 500 });
  });
  await assertFails(getDoc(doc(member('bob'), 'users/alice')));
  await assertSucceeds(getDoc(doc(withRole('root', 'admin'), 'users/alice')));
  await assertFails(getDoc(doc(withRole('root', 'admin'), 'users/alice/checkIns/2026-11-27')));
});

// ───────────── public profile + Cloudinary avatar ─────────────

const pub = (over = {}) => ({ displayName: 'Ali', bio: 'hi', createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...over });
const GOOD_URL = 'https://res.cloudinary.com/bnstpszu/image/upload/v1/welltogether/avatars/abc.jpg';

test('public profile: anyone signed in can read, only owner writes', async () => {
  await assertSucceeds(setDoc(doc(member('alice'), 'publicProfiles/alice'), pub()));
  await assertSucceeds(getDoc(doc(member('bob'), 'publicProfiles/alice')));
  await assertFails(setDoc(doc(member('bob'), 'publicProfiles/alice'), pub()));
  await assertFails(getDoc(doc(anon(), 'publicProfiles/alice')));
});

test('avatar must be a secure URL from OUR Cloudinary cloud', async () => {
  const ref = doc(member('alice'), 'publicProfiles/alice');
  await assertSucceeds(setDoc(ref, pub({ avatar: { url: GOOD_URL, publicId: 'welltogether/avatars/abc' } })));
  await assertFails(setDoc(ref, pub({ avatar: { url: 'https://evil.example.com/x.jpg', publicId: 'x' } })));
  await assertFails(setDoc(ref, pub({ avatar: { url: 'https://res.cloudinary.com/othercloud/image/upload/x.jpg', publicId: 'x' } })));
  await assertFails(setDoc(ref, pub({ avatar: { url: 'http://res.cloudinary.com/bnstpszu/image/upload/x.jpg', publicId: 'x' } })));
  await assertFails(setDoc(ref, pub({ avatar: { url: GOOD_URL, publicId: 'x', extra: 1 } })));
});

// ───────────── private logs + staff access ─────────────

test('owner can write a valid check-in; invalid values are rejected', async () => {
  const db = member('alice');
  const good = { date: Timestamp.now(), waterML: 1500, sleepHours: 7.5, mood: 'good', note: 'ok', customValues: {}, updatedAt: serverTimestamp() };
  await assertSucceeds(setDoc(doc(db, 'users/alice/checkIns/2026-11-27'), good));
  await assertFails(setDoc(doc(db, 'users/alice/checkIns/not-a-date'), good));
  await assertFails(setDoc(doc(db, 'users/alice/checkIns/2026-11-28'), { ...good, sleepHours: 99 }));
  await assertFails(setDoc(doc(db, 'users/alice/checkIns/2026-11-28'), { ...good, mood: 'ecstatic' }));
  await assertFails(setDoc(doc(member('bob'), 'users/alice/checkIns/2026-11-29'), good));
});

test('coach reads workouts only for ASSIGNED members; advisor reads meals/check-ins, not workouts', async () => {
  await seed(async (db) => {
    await setDoc(doc(db, 'users/alice/workouts/w1'), { name: 'Push day' });
    await setDoc(doc(db, 'users/alice/meals/m1'), { name: 'Oats' });
    await setDoc(doc(db, 'users/alice/checkIns/2026-11-27'), { waterML: 1 });
    await setDoc(doc(db, 'assignments/coach1_alice'), { staffUid: 'coach1', memberUid: 'alice' });
    await setDoc(doc(db, 'assignments/adv1_alice'), { staffUid: 'adv1', memberUid: 'alice' });
  });
  const coach = withRole('coach1', 'fitnessCoach');
  const advisor = withRole('adv1', 'advisor');
  const strangerCoach = withRole('coach2', 'fitnessCoach');

  await assertSucceeds(getDoc(doc(coach, 'users/alice/workouts/w1')));
  await assertFails(getDoc(doc(coach, 'users/alice/meals/m1')));        // coach: training data only
  await assertFails(getDoc(doc(strangerCoach, 'users/alice/workouts/w1'))); // not assigned

  await assertSucceeds(getDoc(doc(advisor, 'users/alice/meals/m1')));
  await assertSucceeds(getDoc(doc(advisor, 'users/alice/checkIns/2026-11-27')));
  await assertFails(getDoc(doc(advisor, 'users/alice/workouts/w1')));   // advisor: nutrition/wellness only
  await assertFails(setDoc(doc(coach, 'users/alice/workouts/w2'), { name: 'x' })); // staff can't write
});

test('a member cannot grant themselves staff access via assignments', async () => {
  await assertFails(setDoc(doc(member('alice'), 'assignments/alice_alice'), { staffUid: 'alice', memberUid: 'alice' }));
  await assertSucceeds(setDoc(doc(withRole('root', 'admin'), 'assignments/coach1_alice'), { staffUid: 'coach1', memberUid: 'alice' }));
});

// ───────────── badges / notifications ─────────────

test('badges are create-once and immutable', async () => {
  const ref = doc(member('alice'), 'users/alice/badges/first_workout');
  await assertSucceeds(setDoc(ref, { earnedAt: serverTimestamp() }));
  await assertFails(updateDoc(ref, { earnedAt: serverTimestamp() }));
  await assertFails(deleteDoc(ref));
  await assertFails(setDoc(doc(member('alice'), 'users/alice/badges/x'), { earnedAt: serverTimestamp(), extra: 1 }));
});

const note = (over = {}) => ({ kind: 'friendRequest', title: 'New request', body: 'Bob wants to connect', date: Timestamp.now(), isRead: false, fromUid: 'bob', ...over });

test('notifications: others may drop a valid one but cannot read it; cannot fake a badge', async () => {
  await assertSucceeds(setDoc(doc(member('bob'), 'users/alice/notifications/n1'), note()));
  await assertFails(getDoc(doc(member('bob'), 'users/alice/notifications/n1')));
  await assertSucceeds(getDoc(doc(member('alice'), 'users/alice/notifications/n1')));
  await assertFails(setDoc(doc(member('bob'), 'users/alice/notifications/n2'), note({ kind: 'badgeEarned' })));
  await assertFails(setDoc(doc(member('bob'), 'users/alice/notifications/n3'), note({ fromUid: 'carol' })));
  await assertSucceeds(updateDoc(doc(member('alice'), 'users/alice/notifications/n1'), { isRead: true }));
  await assertFails(updateDoc(doc(member('alice'), 'users/alice/notifications/n1'), { title: 'changed' }));
});

// ───────────── friends ─────────────

test('friend request: only sender creates (as pending); only recipient answers', async () => {
  await assertSucceeds(setDoc(doc(member('alice'), 'friendRequests/alice_bob'),
    { fromUid: 'alice', toUid: 'bob', status: 'pending', createdAt: serverTimestamp() }));
  await assertFails(setDoc(doc(member('mallory'), 'friendRequests/alice_carol'),
    { fromUid: 'alice', toUid: 'carol', status: 'pending', createdAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(member('alice'), 'friendRequests/alice_bob'), { status: 'accepted' })); // sender can't self-accept
  await assertSucceeds(updateDoc(doc(member('bob'), 'friendRequests/alice_bob'), { status: 'accepted' }));
  await assertFails(getDoc(doc(member('mallory'), 'friendRequests/alice_bob')));
});

test('friendship only appears together with an accepted request by the recipient', async () => {
  await seed((db) => setDoc(doc(db, 'friendRequests/alice_bob'), { fromUid: 'alice', toUid: 'bob', status: 'pending', createdAt: Timestamp.now() }));
  const db = member('bob');
  // friendship alone → denied
  await assertFails(setDoc(doc(db, 'friendships/alice_bob'), { members: ['alice', 'bob'], since: serverTimestamp() }));
  // accept + create friendship in one batch → allowed
  const batch = writeBatch(db);
  batch.update(doc(db, 'friendRequests/alice_bob'), { status: 'accepted' });
  batch.set(doc(db, 'friendships/alice_bob'), { members: ['alice', 'bob'], since: serverTimestamp() });
  await assertSucceeds(batch.commit());
  // the SENDER cannot forge the friendship
  await seed((adm) => setDoc(doc(adm, 'friendRequests/carol_dave'), { fromUid: 'carol', toUid: 'dave', status: 'pending', createdAt: Timestamp.now() }));
  const cdb = member('carol');
  const forged = writeBatch(cdb);
  forged.set(doc(cdb, 'friendships/carol_dave'), { members: ['carol', 'dave'], since: serverTimestamp() });
  await assertFails(forged.commit());
});

// ───────────── staff feedback / moderation / catalogues ─────────────

test('feedback: only assigned staff create; member can only mark read', async () => {
  await seed((db) => setDoc(doc(db, 'assignments/coach1_alice'), { staffUid: 'coach1', memberUid: 'alice' }));
  const fb = { staffUid: 'coach1', staffRole: 'fitnessCoach', memberUid: 'alice', category: 'form', subject: 'Squat depth',
               body: 'Go a little lower.', createdAt: serverTimestamp() };
  await assertSucceeds(setDoc(doc(withRole('coach1', 'fitnessCoach'), 'feedback/f1'), fb));
  await assertFails(setDoc(doc(withRole('coach2', 'fitnessCoach'), 'feedback/f2'), { ...fb, staffUid: 'coach2' })); // unassigned
  await assertFails(setDoc(doc(member('alice'), 'feedback/f3'), { ...fb, staffUid: 'alice', staffRole: 'member' })); // member can't author
  await assertSucceeds(updateDoc(doc(member('alice'), 'feedback/f1'), { readAt: Timestamp.now() }));
  await assertFails(updateDoc(doc(member('alice'), 'feedback/f1'), { body: 'rewritten' }));
});

test('reports are admin-only to read; audit log is append-only', async () => {
  await assertSucceeds(setDoc(doc(member('alice'), 'reports/r1'),
    { reporterUid: 'alice', targetType: 'post', targetId: 'p1', reason: 'spam', priority: 'low', status: 'open', createdAt: serverTimestamp() }));
  await assertFails(getDoc(doc(member('bob'), 'reports/r1')));
  await assertSucceeds(getDoc(doc(withRole('root', 'admin'), 'reports/r1')));
  const admin = withRole('root', 'admin');
  await assertSucceeds(setDoc(doc(admin, 'moderationAudit/a1'), { adminUid: 'root', action: 'dismiss' }));
  await assertFails(updateDoc(doc(admin, 'moderationAudit/a1'), { action: 'edited' }));
  await assertFails(deleteDoc(doc(admin, 'moderationAudit/a1')));
  await assertFails(setDoc(doc(member('alice'), 'moderationAudit/a2'), { adminUid: 'alice', action: 'x' }));
});

test('catalogues are readable by members but never writable from a client', async () => {
  await seed((db) => setDoc(doc(db, 'exercises/pushup'), { name: 'Push-up' }));
  await assertSucceeds(getDoc(doc(member('alice'), 'exercises/pushup')));
  await assertFails(setDoc(doc(member('alice'), 'exercises/hack'), { name: 'x' }));
  await assertFails(setDoc(doc(withRole('root', 'admin'), 'foods/hack'), { name: 'x' })); // even admins: seed script only
});

test('unknown collections are closed', async () => {
  await assertFails(setDoc(doc(member('alice'), 'secrets/s1'), { a: 1 }));
  await assertFails(getDoc(doc(withRole('root', 'admin'), 'secrets/s1')));
});
