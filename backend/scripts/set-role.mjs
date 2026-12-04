// Assign a role to an existing account. This is the ONLY way a user becomes coach / advisor / admin.
//
//   node scripts/set-role.mjs <email> <member|fitnessCoach|advisor|admin>
//
// The person must already have signed up in the app. The role is stored as an Auth custom claim,
// which Firestore rules read as request.auth.token.role. Clients cannot write claims.
// The app picks up the new role the next time its ID token refreshes (sign out/in, or within ~1 hour).
import { auth, confirmReal, PROJECT_ID } from './_admin.mjs';

const ROLES = ['member', 'fitnessCoach', 'advisor', 'admin'];
const [email, role] = process.argv.slice(2).filter((a) => !a.startsWith('--'));

if (!email || !ROLES.includes(role)) {
  console.error(`Usage: node scripts/set-role.mjs <email> <${ROLES.join('|')}>`);
  process.exit(2);
}

await confirmReal(`set ${email} to "${role}"`);
const user = await auth.getUserByEmail(email.trim().toLowerCase());
// "member" is the default: clear the claim instead of storing it.
await auth.setCustomUserClaims(user.uid, role === 'member' ? null : { role });
console.log(`✅ ${user.email} (${user.uid}) on ${PROJECT_ID} is now: ${role}`);
console.log('   Ask them to sign out and back in so the app refreshes their token.');
