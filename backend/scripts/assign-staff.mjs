// Link a coach or advisor to a member. Staff can only see members linked this way.
//
//   node scripts/assign-staff.mjs <staffEmail> <memberEmail>
//
// Both people must have logged in to the app once, and the staff account needs its role first (set-role.mjs).
import { assign, auth, confirmReal, PROJECT_ID } from './_admin.mjs';

const [staffEmail, memberEmail] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (!staffEmail || !memberEmail) {
  console.error('Usage: node scripts/assign-staff.mjs <staffEmail> <memberEmail>');
  process.exit(2);
}

await confirmReal(`link ${staffEmail} → ${memberEmail}`);
const [staff, member] = await Promise.all([staffEmail, memberEmail].map((e) => auth.getUserByEmail(e.trim().toLowerCase())));
try {
  const role = await assign(staff, member);
  console.log(`✅ Linked ${role} ${staffEmail} → member ${memberEmail} on ${PROJECT_ID}`);
} catch (error) {
  console.error(`❌ ${error.message}`);
  process.exit(1);
}
