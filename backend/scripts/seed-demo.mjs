// Fills the database with invented people and sample data for testing and for the demo.
//
//   $env:DEMO_PASSWORD = "<a password you choose>"
//   node scripts/seed-demo.mjs
//
// All accounts use demo.<name>@example.com, an address nobody can own, so real accounts are never touched.
// Running it again puts the demo accounts' sample data back and moves the dates to this week. It also reopens the sample report.
import { assign, auth, confirmReal, db, PROJECT_ID, setRole } from './_admin.mjs';

const password = process.env.DEMO_PASSWORD ?? '';
if (password.length < 8 || !/[a-z]/i.test(password) || !/\d/.test(password)) {
  console.error('Set DEMO_PASSWORD first: at least 8 characters, with a letter and a number.');
  process.exit(2);
}
await confirmReal('add the demo accounts and sample data');

// ───────────── dates (in this computer's time zone, like the app) ─────────────

const daysAgo = (days, hour = 0, minute = 0) => {
  const date = new Date();
  date.setHours(hour, minute, 0, 0);
  date.setDate(date.getDate() - days);
  return date;
};
/** For things that happened: never later than now, whatever time the script runs. */
const past = (days, hour, minute = 0) => new Date(Math.min(daysAgo(days, hour, minute).getTime(), Date.now() - 60_000));
const dayKey = (date) => [date.getFullYear(), date.getMonth() + 1, date.getDate()].map((n) => String(n).padStart(2, '0')).join('-');

// ───────────── people ─────────────

const people = {
  layla: { name: 'Layla Karim', symbol: 'figure.run', bio: 'Training three times a week and loving it.', goal: 'Build strength', level: 'Intermediate', badges: ['first_workout'] },
  omar: { name: 'Omar Saleh', symbol: 'figure.strengthtraining.traditional', bio: 'Always up for a step challenge.', goal: 'Improve fitness', level: 'Intermediate', badges: ['first_workout'] },
  noor: { name: 'Noor Haddad', symbol: 'figure.yoga', bio: 'Yoga in the morning, tea in the evening.', goal: 'Support wellbeing', level: 'Beginner', badges: [] },
  tariq: { name: 'Tariq Aziz', symbol: 'figure.walk', bio: 'New here. Starting with short walks.', goal: 'Stay active', level: 'Beginner', badges: [] },
  coach: { name: 'Rana Yousif', symbol: 'bolt.fill', bio: 'Strength and conditioning coach.', goal: 'Build strength', level: 'Advanced', badges: [], role: 'fitnessCoach' },
  advisor: { name: 'Dana Faris', symbol: 'leaf.fill', bio: 'Nutrition and wellness advisor.', goal: 'Support wellbeing', level: 'Advanced', badges: [], role: 'advisor' },
  admin: { name: 'Yusuf Nasser', symbol: 'heart.fill', bio: 'Keeps the community friendly.', goal: 'Stay active', level: 'Beginner', badges: [], role: 'admin' },
};

for (const [key, person] of Object.entries(people)) {
  person.email = `demo.${key}@example.com`;
  const existing = await auth.getUserByEmail(person.email).catch((error) => {
    if (error.code === 'auth/user-not-found') return null;
    throw error;
  });
  person.uid = existing
    ? (await auth.updateUser(existing.uid, { password })).uid
    : (await auth.createUser({ email: person.email, password, displayName: person.name })).uid;
}
const id = Object.fromEntries(Object.entries(people).map(([key, person]) => [key, person.uid]));

const batch = db.batch();
const set = (path, data) => batch.set(db.doc(path), data);

for (const person of Object.values(people)) {
  const shared = { displayName: person.name, username: person.email.split('@')[0].replace('.', '_'), bio: person.bio,
    avatarSymbol: person.symbol, joinedDate: daysAgo(40, 10) };
  set(`users/${person.uid}`, { ...shared, email: person.email, fitnessGoal: person.goal, experience: person.level,
    weeklyTarget: 3, wellnessPriorities: ['Hydration', 'Sleep'], onboardingComplete: true });
  set(`publicProfiles/${person.uid}`, { ...shared, visibility: 'Everyone', badges: person.badges });
}

// ───────────── Layla's and Omar's own data ─────────────

const exercise = (exerciseID, loadKg, reps, n) => ({
  id: `${exerciseID}-${n}`, exerciseID, sets: [1, 2, 3].map((s) => ({ id: `s${s}`, loadKg, reps, completed: true })),
});
const workout = (key, n, days, name, durationMinutes, exercises) =>
  set(`users/${id[key]}/workouts/demo-w${n}`, { id: `demo-w${n}`, name, date: past(days, 18), durationMinutes, exercises, note: '' });

[[1, 1, 16], [2, 3, 16], [3, 6, 14], [4, 8, 14], [5, 11, 12], [6, 14, 12]].forEach(([n, days, load]) => n % 2
  ? workout('layla', n, days, 'Lower body', 42, [exercise('ex-goblet-squat', load, 10, n), exercise('ex-glute-bridge', 0, 15, n)])
  : workout('layla', n, days, 'Upper body', 38, [exercise('ex-db-row', load - 2, 10, n), exercise('ex-pushup', 0, 12, n)]));
workout('omar', 1, 2, 'Full body', 45, [exercise('ex-pushup', 0, 15, 1), exercise('ex-goblet-squat', 20, 10, 1)]);

const steps = { layla: [5200, 8400, 7900], omar: [6100, 9300, 8800] };
for (const [key, list] of Object.entries(steps)) {
  list.forEach((count, days) => {
    const date = daysAgo(days);
    set(`users/${id[key]}/activity/${dayKey(date)}`, { date, steps: count, activeMinutes: 25 + days * 5 });
  });
  for (const badge of people[key].badges) set(`users/${id[key]}/badges/${badge}`, { earnedAt: past(key === 'layla' ? 14 : 2, 19) });
  for (const [goal, name, dailyTarget, unit] of [['goal-water', 'Water', 2000, 'ml'], ['goal-sleep', 'Sleep', 8, 'hours']]) {
    set(`users/${id[key]}/goals/${goal}`, { id: goal, name, category: name, dailyTarget, unit, startDate: daysAgo(30), reminderEnabled: false, isBuiltIn: true });
  }
}

[[2100, 7.5, 'good'], [1800, 8, 'great'], [2200, 6.5, 'okay'], [2000, 8, 'good'], [1500, 7, 'low'], [2400, 8.5, 'great']]
  .forEach(([waterML, sleepHours, mood], index) => {
    const date = daysAgo(index + 1);   // today is left open, to show a check-in in the demo
    set(`users/${id.layla}/checkIns/${dayKey(date)}`, { date, waterML, sleepHours, mood, note: '', customValues: {} });
  });
for (const days of [0, 1, 2, 3]) {
  for (const [foodID, meal, hour] of [['food-oats', 'Breakfast', 8], ['food-chicken-rice', 'Lunch', 13], ['food-banana', 'Snack', 17]]) {
    const entry = `demo-m${days}-${meal.toLowerCase()}`;
    set(`users/${id.layla}/meals/${entry}`, { id: entry, foodID, quantity: 1, unit: 'serving', meal, date: past(days, hour) });
  }
}

// ───────────── friends, posts and groups ─────────────

const befriend = (a, b, days) => {
  const members = [id[a], id[b]].sort();
  set(`friendships/${members.join('_')}`, { members, since: past(days, 12) });
};
befriend('layla', 'omar', 20);
befriend('layla', 'noor', 15);

// Waiting for an answer, unless Tariq and Layla became friends in an earlier test.
const pair = [id.layla, id.tariq].sort().join('_');
if (!(await db.doc(`friendships/${pair}`).get()).exists) {
  set(`friendRequests/${id.tariq}_${id.layla}`, { fromUid: id.tariq, toUid: id.layla, createdAt: past(0, 9) });
}

const post = (path, author, text, date, extra = {}) =>
  set(path, { authorID: id[author], text, date, audience: 'Public', likedBy: [], comments: {}, visibleTo: [], ...extra });
const comment = (key, author, text, date) => ({ [key]: { id: key, authorID: id[author], text, date } });

post('posts/demo-1', 'layla', 'New best on goblet squats today. Slow and steady works!', past(1, 19), {
  sharedWorkout: { name: 'Lower body', durationMinutes: 42, sets: 6, volumeKg: 480 }, attachedWorkoutID: 'demo-w1',
  likedBy: [id.omar, id.noor], comments: comment('demo-c1', 'omar', 'Great work, see you on Sunday!', past(1, 20)) });
post('posts/demo-2', 'omar', 'Who is joining the step challenge this week?', past(2, 9), { likedBy: [id.layla] });
post('posts/demo-3', 'noor', 'Ten quiet minutes of stretching before bed helped me sleep.', past(3, 21), {
  audience: 'Friends', visibleTo: [id.layla] });
post('posts/demo-4', 'tariq', 'Lose 10 kg in 3 days with this one tea. Message me!', past(1, 11));

const group = (key, name, category, about, host, members, isPrivate = false) => set(`groups/${key}`, {
  id: key, name, category, about, guidelines: 'Be kind, stay on topic and give no medical advice.', isPrivate,
  hostID: id[host], memberIDs: [host, ...members].map((member) => id[member]) });
group('demo-runners', 'Morning Runners', 'Running', 'Easy runs before the heat, for every pace.', 'omar', ['layla']);
group('demo-movers', 'Mindful Movers', 'Wellbeing', 'Stretching, breathing and better sleep.', 'noor', ['layla'], true);
post('groups/demo-runners/posts/demo-g1', 'omar', 'Meeting on Saturday at 6:30. Bring water!', past(1, 17), {
  audience: 'Group', groupID: 'demo-runners', likedBy: [id.layla] });

// ───────────── challenges ─────────────

const total = (key) => steps[key].reduce((sum, count) => sum + count, 0);
const challenge = (key, name, typeName, unit, target, host, totals, visibility, invited = []) => set(`challenges/${key}`, {
  name, typeName, unit, targetPerParticipant: target, startDate: daysAgo(2), endDate: daysAgo(-7, 23, 59), hostID: id[host],
  isFinished: false, totals, participantIDs: Object.keys(totals), pendingInviteeIDs: invited, visibility, visibleTo: [] });
challenge('demo-steps', 'Step it up', 'Total steps', 'steps', 60000, 'omar',
  { [id.omar]: total('omar'), [id.layla]: total('layla') }, 'Invite only', [id.noor]);
challenge('demo-open', 'Five workouts together', 'Workouts', 'workouts', 5, 'noor', { [id.noor]: 1 }, 'Open');

// ───────────── coach, advisor and admin ─────────────

const feedback = (key, staff, category, subject, body, days) => set(`feedback/${key}`, {
  staffID: id[staff], memberID: id.layla, senderName: people[staff].name, senderRole: people[staff].role, category, subject, body,
  date: past(days, 15), memberReplies: {}, staffReplies: {} });
feedback('demo-f1', 'coach', 'Progress', 'Strong two weeks', 'Your squat load went up steadily. Keep the last two reps slow and controlled.', 1);
feedback('demo-f2', 'advisor', 'Hydration', 'Water on busy days', 'You reach your goal on most days. Try a glass before lunch on the busy ones.', 2);

set('reports/demo-r1', { id: 'demo-r1', contentType: 'Post', reason: 'Misleading health claim', priority: 'High', status: 'Open',
  reportedUserID: id.tariq, excerpt: 'Lose 10 kg in 3 days with this one tea. Message me!', date: past(1, 12), postID: 'demo-4',
  details: 'This is not safe advice.', reporterID: id.omar });
// So the report can be shown again after an earlier rehearsal.
batch.delete(db.doc('removedContent/demo-4'));
batch.delete(db.doc(`suspensions/${id.tariq}`));

await batch.commit();
for (const person of Object.values(people)) await setRole(person, person.role ?? 'member');
await assign(people.coach, people.layla);
await assign(people.advisor, people.layla);

console.log(`✅ Demo data is ready on ${PROJECT_ID}. Log in with the DEMO_PASSWORD you chose:`);
for (const person of Object.values(people)) console.log(`   ${person.email.padEnd(28)} ${person.name.padEnd(14)} ${person.role ?? 'member'}`);
