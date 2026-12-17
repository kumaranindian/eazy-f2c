// One-off fix: recompute `cutoffDateTime` on orders placed against weekly /
// custom-days schedules, which were saved with the wrong (too late) cutoff
// by the old "furthest upcoming ordering day" logic.
//
// The correct cutoff mirrors lib/features/customer/services/schedule_cutoff.dart,
// evaluated in IST (Asia/Kolkata, UTC+05:30, no DST) as of the order's createdAt.
//
// Only orders whose stored cutoff is still in the future AND later than the
// correct cutoff are changed (those are the ones that stay wrongly editable).
//
// Usage (from scripts/). Auth: set GOOGLE_OAUTH_ACCESS_TOKEN=$(gcloud auth
// print-access-token) to use the active gcloud account, otherwise
// Application Default Credentials are used.
//   node fix_order_cutoffs.js --env dev                       # dry run
//   node fix_order_cutoffs.js --env dev --schedule <id>       # dry run, one schedule
//   node fix_order_cutoffs.js --env dev --apply               # write changes

const { Firestore, Timestamp } = require('@google-cloud/firestore');
const { OAuth2Client } = require('google-auth-library');

const PROJECTS = {
  dev: 'f2c-dev-ddd82',
  test: 'f2c-test',
  uat: 'f2c-uat',
  prod: 'f2c-prod',
};
const IST_OFFSET_MS = 330 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

function parseArgs(argv) {
  const args = { apply: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--apply') args.apply = true;
    else if (a === '--env') args.env = argv[++i];
    else if (a === '--schedule') args.schedule = argv[++i];
    else throw new Error(`Unknown argument: ${a}`);
  }
  if (!PROJECTS[args.env]) {
    throw new Error('--env must be one of: ' + Object.keys(PROJECTS).join(', '));
  }
  return args;
}

// ---- IST calendar-day helpers ---------------------------------------------
// A "day" is the UTC-midnight ms value of the IST calendar date, so day
// arithmetic is plain +DAY_MS and weekday is getUTCDay().

function toDate(value) {
  if (value == null) return null;
  if (typeof value.toDate === 'function') return value.toDate();
  if (typeof value === 'string') {
    // Strings like "2026-12-16T00:00:00.000" have no zone: treat as IST wall time.
    const m = value.match(/^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2}))?/);
    if (m) {
      return new Date(
        Date.UTC(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0)) - IST_OFFSET_MS,
      );
    }
    return new Date(value);
  }
  if (value instanceof Date) return value;
  return null;
}

function istDay(date) {
  const shifted = new Date(date.getTime() + IST_OFFSET_MS);
  return Date.UTC(shifted.getUTCFullYear(), shifted.getUTCMonth(), shifted.getUTCDate());
}

// Dart weekday: 1=Mon .. 7=Sun
function weekday(day) {
  const js = new Date(day).getUTCDay(); // 0=Sun .. 6=Sat
  return js === 0 ? 7 : js;
}

function parseTime(value) {
  const parts = String(value || '').split(':');
  if (parts.length >= 2) {
    const h = parseInt(parts[0].trim(), 10);
    const m = parseInt(parts[1].trim(), 10);
    if (h >= 0 && h <= 23 && m >= 0 && m <= 59) return [h, m];
  }
  return [23, 59];
}

function lastOrderingDay(schedule, asOf) {
  const today = istDay(asOf);
  const startDay = istDay(toDate(schedule.scheduledDate));
  const endDate = toDate(schedule.recurrenceEndDate);
  const endDay = endDate ? istDay(endDate) : null;
  const from = today < startDay ? startDay : today;
  const cap = (d) => (endDay != null && d > endDay ? endDay : d);

  const type = schedule.recurrenceType || 'oneTime';
  if (type === 'oneTime') return startDay;
  if (type === 'daily') return cap(from);

  const days = new Set(
    (schedule.recurrenceDaysOfWeek || []).map(Number).filter((d) => d >= 1 && d <= 7),
  );
  if (days.size === 0) return startDay;
  if (days.size === 7) return endDay != null ? endDay : from;

  let cutoff = from;
  while (!days.has(weekday(cutoff))) cutoff += DAY_MS;
  for (;;) {
    const next = cutoff + DAY_MS;
    if (!days.has(weekday(next))) break;
    if (endDay != null && next > endDay) break;
    cutoff = next;
  }
  return cap(cutoff);
}

function cutoffDateTime(schedule, asOf) {
  const day = lastOrderingDay(schedule, asOf);
  const [h, m] = parseTime(schedule.endTime);
  return new Date(day + (h * 60 + m) * 60 * 1000 - IST_OFFSET_MS);
}

function fmt(date) {
  if (!date) return '(none)';
  return new Date(date.getTime() + IST_OFFSET_MS).toISOString().replace('T', ' ').slice(0, 16) + ' IST';
}

// ---- main -----------------------------------------------------------------

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const projectId = PROJECTS[args.env];
  // Prefer an explicit OAuth token (e.g. `gcloud auth print-access-token`)
  // so the active gcloud account is used instead of Application Default
  // Credentials, which may belong to a different account.
  const token = process.env.GOOGLE_OAUTH_ACCESS_TOKEN;
  let db;
  if (token) {
    const authClient = new OAuth2Client();
    authClient.setCredentials({ access_token: token });
    db = new Firestore({ projectId, authClient });
  } else {
    db = new Firestore({ projectId });
  }
  const now = new Date();

  console.log(`Project: ${projectId}  Mode: ${args.apply ? 'APPLY' : 'DRY RUN'}`);

  let schedules;
  if (args.schedule) {
    const doc = await db.collection('operational_schedules').doc(args.schedule).get();
    if (!doc.exists) throw new Error(`Schedule ${args.schedule} not found`);
    schedules = [doc];
  } else {
    const snap = await db
      .collection('operational_schedules')
      .where('recurrenceType', 'in', ['weekly', 'customDays'])
      .get();
    schedules = snap.docs;
  }

  const updates = [];
  for (const sDoc of schedules) {
    const schedule = sDoc.data();
    const orders = await db.collection('orders').where('scheduleId', '==', sDoc.id).get();
    for (const oDoc of orders.docs) {
      const order = oDoc.data();
      const stored = toDate(order.cutoffDateTime);
      const createdAt = toDate(order.createdAt);
      if (!stored || !createdAt) continue;
      if (stored <= now) continue; // already past: no longer affects editing

      const correct = cutoffDateTime(schedule, createdAt);
      if (stored.getTime() <= correct.getTime()) continue;

      updates.push({ ref: oDoc.ref, correct });
      console.log(
        [
          `order ${oDoc.id}`,
          `schedule "${schedule.scheduleName}" (${sDoc.id})`,
          `status ${order.status}`,
          `customer ${order.customerName || order.customerId || '?'}`,
          `placed ${fmt(createdAt)}`,
          `cutoff ${fmt(stored)} -> ${fmt(correct)}`,
        ].join(' | '),
      );
    }
  }

  console.log(`\nSchedules checked: ${schedules.length}. Orders to fix: ${updates.length}.`);

  if (!args.apply) {
    console.log('Dry run only. Re-run with --apply to write these changes.');
    return;
  }

  for (let i = 0; i < updates.length; i += 400) {
    const batch = db.batch();
    for (const u of updates.slice(i, i + 400)) {
      batch.update(u.ref, {
        cutoffDateTime: Timestamp.fromDate(u.correct),
      });
    }
    await batch.commit();
  }
  console.log(`Updated ${updates.length} order(s).`);
}

main()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('Error:', err.message || err);
    process.exit(1);
  });
