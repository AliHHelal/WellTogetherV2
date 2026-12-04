// Link a coach or advisor to a member. Staff can only read data for members linked this way.
//
//   node scripts/assign-staff.mjs <staffEmail> <memberEmail>
//
// Creates assignments/{staffUid}_{memberUid}. The staff account must already have the matching role
// (see set-role.mjs); the Firestore rules check both the role claim and this document.
import { auth, db, confirmReal, PROJECT_ID } from './_admin.mjs';
import { FieldValue } from 'firebase-admin/firestore';

const [staffEmail, memberEmail] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (!staffEmail || !memberEmail) {
  console.error('Usage: node scripts/assign-staff.mjs <staffEmail> <memberEmail>');
  process.exit(2);
}

await confirmReal(`link ${staffEmail} → ${memberEmail}`);
const staff = await auth.getUserByEmail(staffEmail.trim().toLowerCase());
const member = await auth.getUserByEmail(memberEmail.trim().toLowerCase());
const staffRole = staff.customClaims?.role;
if (staffRole !== 'fitnessCoach' && staffRole !== 'advisor') {
  console.error(`❌ ${staffEmail} has role "${staffRole ?? 'member'}". Run set-role.mjs first (fitnessCoach or advisor).`);
  process.exit(1);
}
await db.doc(`assignments/${staff.uid}_${member.uid}`).set({
  staffUid: staff.uid, memberUid: member.uid, staffRole, createdAt: FieldValue.serverTimestamp(),
});
console.log(`✅ Linked ${staffRole} ${staffEmail} → member ${memberEmail} on ${PROJECT_ID}`);
