// Firestore rules tests. Run with:  npm run test:rules   (starts the Firestore emulator for you)
import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds as ok, assertFails as no } from '@firebase/rules-unit-testing';
import {
  doc, collection, query, where, getDoc, getDocs, setDoc, updateDoc, deleteDoc, writeBatch,
  serverTimestamp, Timestamp, arrayUnion, arrayRemove, deleteField, setLogLevel,
} from 'firebase/firestore';

setLogLevel('silent');   // refused writes are expected here
let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-welltogether-rules',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

// ───────────── helpers ─────────────

const as = (uid, role) => env.authenticatedContext(uid, { email: `${uid}@test.dev`, ...(role ? { role } : {}) }).firestore();
const nobody = () => env.unauthenticatedContext().firestore();
const seed = (docs) => env.withSecurityRulesDisabled(async (c) => {
  for (const [path, data] of Object.entries(docs)) await setDoc(doc(c.firestore(), path), data);
});
const at = (db, path) => doc(db, path);
const now = () => Timestamp.now();
const inDays = (n) => Timestamp.fromMillis(Date.now() + n * 86_400_000);
const PHOTO = 'https://res.cloudinary.com/bnstpszu/image/upload/v1/abc.jpg';

const account = (over = {}) => ({
  displayName: 'Alice', username: '', email: 'alice@test.dev', bio: '', fitnessGoal: 'Stay active', experience: 'Beginner',
  weeklyTarget: 3, wellnessPriorities: ['Sleep'], onboardingComplete: true, joinedDate: now(), ...over,
});
const profile = (over = {}) => ({
  displayName: 'Alice', username: '', bio: 'hi', visibility: 'Friends', badges: [], joinedDate: now(), ...over,
});
const post = (over = {}) => ({
  authorID: 'alice', text: 'hello', date: now(), audience: 'Public', likedBy: [], comments: {}, visibleTo: [], ...over,
});
const group = (over = {}) => ({
  id: 'g1', name: 'Runners', category: 'Running', about: 'We run', guidelines: 'Be kind', isPrivate: false,
  hostID: 'alice', memberIDs: ['alice'], ...over,
});
const challenge = (over = {}) => ({
  name: 'Steps', typeName: 'Total steps', targetPerParticipant: 100, startDate: now(), endDate: inDays(5), hostID: 'alice',
  isFinished: false, totals: { alice: 0 }, unit: 'steps', visibility: 'Invite only', participantIDs: ['alice'],
  pendingInviteeIDs: ['bob'], visibleTo: [], ...over,
});
const feedback = (over = {}) => ({
  staffID: 'coach', memberID: 'alice', senderName: 'Rana', senderRole: 'fitnessCoach', category: 'Form', subject: 'Squat depth',
  body: 'Go a little lower.', date: now(), memberReplies: {}, staffReplies: {}, ...over,
});
const report = (over = {}) => ({
  id: 'r1', contentType: 'Post', reason: 'Spam', priority: 'Normal', status: 'Open', reportedUserID: 'bob', excerpt: 'buy now',
  date: now(), postID: 'p1', details: '', reporterID: 'alice', ...over,
});
const comment = (authorID, over = {}) => ({ id: 'c1', authorID, text: 'nice', date: now(), ...over });

// ───────────── accounts and roles ─────────────

test('signed-out users get nothing', async () => {
  await seed({ 'publicProfiles/alice': profile(), 'posts/p1': post(), 'groups/g1': group() });
  for (const path of ['publicProfiles/alice', 'posts/p1', 'groups/g1', 'users/alice']) await no(getDoc(at(nobody(), path)));
});

test('people create only their own account, with their own email', async () => {
  await ok(setDoc(at(as('alice'), 'users/alice'), account()));
  await no(setDoc(at(as('alice'), 'users/bob'), account()));
  await no(setDoc(at(as('bob'), 'users/bob'), account()));   // alice's email
});

test('nobody can give themselves a role', async () => {
  await no(setDoc(at(as('alice'), 'users/alice'), account({ role: 'admin' })));
  await no(setDoc(at(as('alice'), 'publicProfiles/alice'), profile({ staffRole: 'advisor' })));
  await seed({ 'users/alice': account(), 'publicProfiles/alice': profile() });
  await no(updateDoc(at(as('alice'), 'users/alice'), { role: 'admin' }));
  await no(updateDoc(at(as('alice'), 'publicProfiles/alice'), { staffRole: 'fitnessCoach' }));
  await no(setDoc(at(as('alice'), 'assignments/alice_bob'), { staffUid: 'alice', memberUid: 'bob', staffRole: 'advisor' }));
});

test('admins see the account list but never private logs', async () => {
  await seed({ 'users/alice': account(), 'users/alice/checkIns/2026-12-25': { waterML: 500 }, 'users/alice/meals/m1': { foodID: 'x' } });
  await no(getDoc(at(as('bob'), 'users/alice')));
  await no(getDocs(collection(as('bob'), 'users')));
  await ok(getDocs(collection(as('root', 'admin'), 'users')));
  await no(getDoc(at(as('root', 'admin'), 'users/alice/checkIns/2026-12-25')));
  await no(getDoc(at(as('root', 'admin'), 'users/alice/meals/m1')));
});

test('photos must come from our Cloudinary cloud', async () => {
  const ref = at(as('alice'), 'publicProfiles/alice');
  await ok(setDoc(ref, profile({ avatarURL: PHOTO })));
  for (const url of ['https://evil.example.com/x.jpg', 'https://res.cloudinary.com/other/image/upload/x.jpg', PHOTO.replace('https', 'http')]) {
    await no(setDoc(ref, profile({ avatarURL: url })));
    await no(setDoc(at(as('alice'), 'posts/p9'), post({ imageURL: url })));
  }
});

// ───────────── private logs, coach and advisor ─────────────

test('impossible values are refused', async () => {
  const db = as('alice');
  const checkIn = { date: now(), waterML: 1500, sleepHours: 7.5, note: '' };
  await ok(setDoc(at(db, 'users/alice/checkIns/2026-12-25'), checkIn));
  await no(setDoc(at(db, 'users/alice/checkIns/someday'), checkIn));
  await no(setDoc(at(db, 'users/alice/checkIns/2026-12-26'), { ...checkIn, sleepHours: 99 }));
  await no(setDoc(at(as('bob'), 'users/alice/checkIns/2026-12-26'), checkIn));
});

const assigned = {
  'assignments/coach_alice': { staffUid: 'coach', memberUid: 'alice', staffRole: 'fitnessCoach' },
  'assignments/adv_alice': { staffUid: 'adv', memberUid: 'alice', staffRole: 'advisor' },
};

test('a coach reads training only, an advisor nutrition and wellness only, both only when assigned', async () => {
  await seed({ ...assigned, 'users/alice/workouts/w1': { name: 'Legs' }, 'users/alice/meals/m1': { foodID: 'x' },
    'users/alice/preferences/training': { weeklyTarget: 3 }, 'users/alice/preferences/targets': { setBy: 'member' },
    'users/alice/preferences/settings': {} });
  const coach = as('coach', 'fitnessCoach'), advisor = as('adv', 'advisor');
  await ok(getDocs(collection(coach, 'users/alice/workouts')));
  await ok(getDoc(at(coach, 'users/alice/preferences/training')));
  await ok(getDocs(collection(advisor, 'users/alice/meals')));
  await ok(getDoc(at(advisor, 'users/alice/preferences/targets')));
  await no(getDocs(collection(coach, 'users/alice/meals')));
  await no(getDocs(collection(advisor, 'users/alice/workouts')));
  await no(getDoc(at(coach, 'users/alice/preferences/settings')));
  await no(getDocs(collection(as('coach2', 'fitnessCoach'), 'users/alice/workouts')));
  await no(getDocs(collection(as('coach'), 'users/alice/workouts')));   // assigned, but the role was taken away
});

test('a coach adds plans and an advisor sets targets, nothing else', async () => {
  await seed({ ...assigned, 'users/alice/routines/mine': { name: 'Mine', source: 'member', exercises: [] } });
  const coach = as('coach', 'fitnessCoach'), advisor = as('adv', 'advisor');
  const plan = { id: 'r', name: 'Week 1', exercises: [], source: 'coach', note: '', createdAt: now() };
  const targets = { targets: { calories: 2300, protein: 120, carbs: 250, fat: 70 }, setBy: 'advisor' };
  await ok(setDoc(at(coach, 'users/alice/routines/r'), plan));
  await no(setDoc(at(coach, 'users/alice/routines/r2'), { ...plan, source: 'member' }));
  await no(updateDoc(at(coach, 'users/alice/routines/mine'), { name: 'Changed' }));
  await no(setDoc(at(coach, 'users/alice/workouts/w'), { name: 'Fake', date: now(), durationMinutes: 1, exercises: [] }));
  await ok(setDoc(at(advisor, 'users/alice/preferences/targets'), targets));
  await no(setDoc(at(coach, 'users/alice/preferences/targets'), targets));
  await no(setDoc(at(advisor, 'users/alice/preferences/targets'), { ...targets, targets: { calories: 100 } }));
});

test('feedback: assigned staff write it, each side only adds its own replies', async () => {
  await seed(assigned);
  const coach = as('coach', 'fitnessCoach'), alice = as('alice');
  await ok(setDoc(at(coach, 'feedback/f1'), feedback()));
  await no(setDoc(at(coach, 'feedback/f2'), feedback({ category: 'Nutrition' })));
  await no(setDoc(at(coach, 'feedback/f2'), feedback({ memberID: 'bob' })));
  await no(setDoc(at(alice, 'feedback/f2'), feedback({ staffID: 'alice' })));
  const reply = { text: 'Thanks', name: 'Alice', date: now() };
  await ok(updateDoc(at(alice, 'feedback/f1'), { memberReadAt: now(), 'memberReplies.a': reply }));
  await no(updateDoc(at(alice, 'feedback/f1'), { 'staffReplies.a': reply }));
  await no(updateDoc(at(alice, 'feedback/f1'), { 'memberReplies.a': deleteField() }));
  await no(updateDoc(at(coach, 'feedback/f1'), { body: 'Something else entirely' }));
  await no(getDoc(at(as('bob'), 'feedback/f1')));
});

// ───────────── notifications ─────────────

const note = (over = {}) => ({ id: 'n1', kind: 'friendRequest', title: 'Request', body: '', date: serverTimestamp(), isRead: false, fromUid: 'bob', ...over });

test('others can add a notification of their own kind, but not read, change or repeat it', async () => {
  const path = 'users/alice/notifications/n1';
  await ok(setDoc(at(as('bob'), path), note()));
  await no(setDoc(at(as('bob'), path), note()));
  await no(getDoc(at(as('bob'), path)));
  await ok(updateDoc(at(as('alice'), path), { isRead: true }));
  for (const kind of ['badgeEarned', 'accountNotice', 'trainingFeedback']) {
    await no(setDoc(at(as('bob'), 'users/alice/notifications/n2'), note({ id: 'n2', kind })));
  }
  await no(setDoc(at(as('bob'), 'users/alice/notifications/n2'), note({ id: 'n2', fromUid: 'carol' })));
});

test('a blocked person can’t send requests or notifications', async () => {
  await seed({ 'publicProfiles/alice': profile(), 'users/alice/preferences/blocks': { ids: ['bob'] } });
  await no(setDoc(at(as('bob'), 'users/alice/notifications/n1'), note()));
  await no(setDoc(at(as('bob'), 'friendRequests/bob_alice'), { fromUid: 'bob', toUid: 'alice', createdAt: serverTimestamp() }));
  await ok(setDoc(at(as('carol'), 'friendRequests/carol_alice'), { fromUid: 'carol', toUid: 'alice', createdAt: serverTimestamp() }));
});

// ───────────── friends ─────────────

test('only the person who was asked can make the friendship', async () => {
  await seed({ 'friendRequests/alice_bob': { fromUid: 'alice', toUid: 'bob', createdAt: now() } });
  const accept = (db, removeRequest) => {
    const batch = writeBatch(db);
    batch.set(at(db, 'friendships/alice_bob'), { members: ['alice', 'bob'], since: serverTimestamp() });
    if (removeRequest) batch.delete(at(db, 'friendRequests/alice_bob'));
    return batch.commit();
  };
  await no(accept(as('alice'), true));    // the sender can't accept
  await no(accept(as('bob'), false));     // the request must go
  await ok(accept(as('bob'), true));
  await no(accept(as('bob'), false));     // no request any more
  await no(getDoc(at(as('carol'), 'friendships/alice_bob')));
  await ok(deleteDoc(at(as('alice'), 'friendships/alice_bob')));
});

test('friend requests are visible to the two people only', async () => {
  await seed({ 'friendRequests/alice_bob': { fromUid: 'alice', toUid: 'bob', createdAt: now() } });
  await no(getDoc(at(as('carol'), 'friendRequests/alice_bob')));
  await no(getDocs(collection(as('carol'), 'friendRequests')));
  await ok(getDocs(query(collection(as('bob'), 'friendRequests'), where('toUid', '==', 'bob'))));
  await no(setDoc(at(as('carol'), 'friendRequests/alice_carol'), { fromUid: 'alice', toUid: 'carol', createdAt: serverTimestamp() }));
});

// ───────────── posts ─────────────

test('friends-only posts are visible to those friends only', async () => {
  await seed({ 'posts/p1': post({ audience: 'Friends', visibleTo: ['bob'] }) });
  await ok(getDoc(at(as('bob'), 'posts/p1')));
  await no(getDoc(at(as('carol'), 'posts/p1')));
  await no(getDocs(collection(as('carol'), 'posts')));
  await ok(getDocs(query(collection(as('carol'), 'posts'), where('audience', '==', 'Public'))));
});

test('people change only their own post, like and comment', async () => {
  await seed({ 'posts/p1': post({ comments: { a1: comment('alice', { id: 'a1' }) } }) });
  const bob = at(as('bob'), 'posts/p1');
  await no(setDoc(at(as('bob'), 'posts/p2'), post()));                               // as alice
  await no(setDoc(at(as('alice'), 'posts/p2'), post({ likedBy: ['bob', 'carol'] })));  // fake likes
  await no(updateDoc(bob, { text: 'hacked' }));
  await ok(updateDoc(bob, { likedBy: arrayUnion('bob') }));
  await no(updateDoc(bob, { likedBy: arrayUnion('carol') }));
  await ok(updateDoc(bob, { likedBy: arrayRemove('bob') }));
  await ok(updateDoc(bob, { 'comments.c1': comment('bob'), touched: 'c1' }));
  await no(updateDoc(bob, { 'comments.c2': comment('carol', { id: 'c2' }), touched: 'c2' }));
  await no(updateDoc(bob, { 'comments.a1': deleteField(), touched: 'a1' }));
  await no(updateDoc(bob, { 'comments.a1': deleteField(), 'comments.c1': comment('bob', { text: 'x' }), touched: 'c1' }));
  await no(updateDoc(bob, { 'comments.c1.text': 'y'.repeat(301), touched: 'c1' }));
  await no(deleteDoc(bob));
  await ok(deleteDoc(at(as('alice'), 'posts/p1')));
});

// ───────────── groups ─────────────

test('public groups can be joined, private ones need the host', async () => {
  await seed({ 'groups/g1': group(), 'groups/g2': group({ id: 'g2', isPrivate: true }) });
  const join = (uid, id, who = uid) => updateDoc(at(as(uid), `groups/${id}`), { memberIDs: arrayUnion(who) });
  await ok(join('bob', 'g1'));
  await no(join('bob', 'g1', 'carol'));
  await no(updateDoc(at(as('bob'), 'groups/g1'), { memberIDs: arrayRemove('alice') }));
  await no(updateDoc(at(as('bob'), 'groups/g1'), { name: 'Mine now' }));
  await no(join('bob', 'g2'));
  await no(join('alice', 'g2', 'bob'));   // bob never asked
  await ok(setDoc(at(as('bob'), 'groupRequests/g2_bob'), { groupID: 'g2', memberID: 'bob', hostID: 'alice', date: serverTimestamp() }));
  await no(join('bob', 'g2'));
  const db = as('alice'), batch = writeBatch(db);
  batch.delete(at(db, 'groupRequests/g2_bob'));
  batch.update(at(db, 'groups/g2'), { memberIDs: arrayUnion('bob') });
  await ok(batch.commit());
});

test('group posts are for members, and the host can remove them', async () => {
  await seed({ 'groups/g1': group({ memberIDs: ['alice', 'bob'] }), 'groups/g1/posts/p1': post({ authorID: 'bob', audience: 'Group', groupID: 'g1' }) });
  const mine = (uid) => post({ authorID: uid, audience: 'Group', groupID: 'g1' });
  await ok(getDocs(collection(as('bob'), 'groups/g1/posts')));
  await no(getDocs(collection(as('carol'), 'groups/g1/posts')));
  await ok(setDoc(at(as('bob'), 'groups/g1/posts/p2'), mine('bob')));
  await no(setDoc(at(as('carol'), 'groups/g1/posts/p3'), mine('carol')));
  await ok(deleteDoc(at(as('alice'), 'groups/g1/posts/p1')));
  await no(deleteDoc(at(as('carol'), 'groups/g1/posts/p2')));
});

// ───────────── challenges ─────────────

test('only invited people join an invite-only challenge, starting from 0', async () => {
  await seed({ 'challenges/c': challenge() });
  const join = (uid, total = 0) => updateDoc(at(as(uid), 'challenges/c'),
    { participantIDs: arrayUnion(uid), pendingInviteeIDs: arrayRemove(uid), [`totals.${uid}`]: total });
  await no(getDoc(at(as('carol'), 'challenges/c')));
  await no(join('carol'));
  await no(join('bob', 500));
  await ok(join('bob'));
});

test('nobody can change someone else’s total, not even the host', async () => {
  await seed({ 'challenges/c': challenge({ totals: { alice: 5, bob: 9 }, participantIDs: ['alice', 'bob'], pendingInviteeIDs: [] }) });
  await ok(updateDoc(at(as('bob'), 'challenges/c'), { 'totals.bob': 20 }));
  await no(updateDoc(at(as('bob'), 'challenges/c'), { 'totals.alice': 0 }));
  await no(updateDoc(at(as('alice'), 'challenges/c'), { 'totals.bob': 0 }));
  await no(updateDoc(at(as('bob'), 'challenges/c'), { isFinished: true }));
  await no(deleteDoc(at(as('bob'), 'challenges/c')));
  await ok(updateDoc(at(as('alice'), 'challenges/c'), { isFinished: true }));
  await no(updateDoc(at(as('bob'), 'challenges/c'), { 'totals.bob': 999 }));   // it is over
  await ok(updateDoc(at(as('bob'), 'challenges/c'), { participantIDs: arrayRemove('bob'), 'totals.bob': deleteField() }));
});

// ───────────── moderation ─────────────

test('reports go to admins, and decisions can’t be rewritten', async () => {
  await ok(setDoc(at(as('alice'), 'reports/r1'), report()));
  await no(setDoc(at(as('bob'), 'reports/r2'), report({ id: 'r2' })));   // as alice
  await no(getDoc(at(as('bob'), 'reports/r1')));                          // the reported person must not see it
  const admin = as('root', 'admin');
  await ok(getDocs(collection(admin, 'reports')));
  await no(updateDoc(at(admin, 'reports/r1'), { excerpt: 'changed' }));
  const entry = { id: 'a1', reportID: 'r1', action: 'Removed post', reason: 'Advertising is spam', adminName: 'Yusuf', adminID: 'root', date: now(), detail: '' };
  const batch = writeBatch(admin);
  batch.update(at(admin, 'reports/r1'), { status: 'Resolved', resolution: 'Removed post' });
  batch.set(at(admin, 'removedContent/p1'), { removedAt: serverTimestamp() });
  batch.set(at(admin, 'moderationAudit/a1'), entry);
  await ok(batch.commit());
  await no(updateDoc(at(admin, 'moderationAudit/a1'), { reason: 'Another reason' }));
  await no(deleteDoc(at(admin, 'moderationAudit/a1')));
  await no(setDoc(at(admin, 'moderationAudit/a2'), { ...entry, reason: '' }));
  await no(getDoc(at(as('alice'), 'moderationAudit/a1')));
  await no(setDoc(at(as('alice'), 'removedContent/p2'), { removedAt: serverTimestamp() }));
});

test('a suspended member can read but not post, comment, like or join until it ends', async () => {
  const world = { 'posts/p1': post(), 'groups/g1': group(), 'suspensions/bob': { until: inDays(1) } };
  await seed(world);
  const bob = as('bob');
  await ok(getDoc(at(bob, 'posts/p1')));
  await no(setDoc(at(bob, 'posts/p2'), post({ authorID: 'bob' })));
  await no(updateDoc(at(bob, 'posts/p1'), { likedBy: arrayUnion('bob') }));
  await no(updateDoc(at(bob, 'posts/p1'), { 'comments.c1': comment('bob'), touched: 'c1' }));
  await no(updateDoc(at(bob, 'groups/g1'), { memberIDs: arrayUnion('bob') }));
  await no(deleteDoc(at(bob, 'suspensions/bob')));
  await seed({ 'suspensions/bob': { until: inDays(-1) } });
  await ok(setDoc(at(bob, 'posts/p2'), post({ authorID: 'bob' })));
});

test('unknown collections are closed', async () => {
  await no(setDoc(at(as('alice'), 'secrets/s1'), { a: 1 }));
  await no(getDoc(at(as('root', 'admin'), 'secrets/s1')));
});
