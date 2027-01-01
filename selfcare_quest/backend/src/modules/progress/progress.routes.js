import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';

function createLocalDateFormatter(timezone) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: timezone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
}

function localDateKey(value, formatter) {
  const parts = Object.fromEntries(
    formatter
      .formatToParts(value)
      .filter((part) => part.type !== 'literal')
      .map((part) => [part.type, part.value]),
  );
  return `${parts.year}-${parts.month}-${parts.day}`;
}

function firstInstantOfLocalDate(dateKey, formatter) {
  const [year, month, day] = dateKey.split('-').map(Number);
  const nominalUtc = Date.UTC(year, month - 1, day);
  let low = nominalUtc - 48 * 60 * 60 * 1000;
  let high = nominalUtc + 48 * 60 * 60 * 1000;

  while (high - low > 1000) {
    const middle = Math.floor((low + high) / 2);
    if (localDateKey(new Date(middle), formatter) >= dateKey) {
      high = middle;
    } else {
      low = middle;
    }
  }

  return new Date(Math.ceil(high / 1000) * 1000);
}

function emptyMonthlyDay(date) {
  return {
    date,
    completed: 0,
    missed: 0,
    skipped: 0,
    pending: 0,
    late: 0,
    points: 0,
    xpEarned: 0,
    xpReversed: 0,
  };
}

function dateKey(value) {
  const date = value instanceof Date ? value : new Date(value);
  return date.toISOString().slice(0, 10);
}

function calculateStreak(activeDays, now) {
  const cursor = new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
  );
  if (!activeDays.has(dateKey(cursor))) {
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  let streak = 0;
  while (activeDays.has(dateKey(cursor))) {
    streak += 1;
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  return streak;
}

export function createProgressRouter({ db, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/monthly', async (request, response) => {
    const timezone =
      db
        .prepare('SELECT timezone FROM settings WHERE user_id = ?')
        .get(request.auth.userId)?.timezone ?? 'UTC';
    const formatter = createLocalDateFormatter(timezone);
    const currentMonth = localDateKey(new Date(), formatter).slice(0, 7);
    const requestedMonth = request.query.month ?? currentMonth;
    if (
      typeof requestedMonth !== 'string' ||
      !/^[1-9]\d{3}-(0[1-9]|1[0-2])$/.test(requestedMonth)
    ) {
      throw ApiError.badRequest(
        'Query parameter "month" must use YYYY-MM format.',
      );
    }

    const [year, month] = requestedMonth.split('-').map(Number);
    const daysInMonth = new Date(Date.UTC(year, month, 0)).getUTCDate();
    const startDate = `${requestedMonth}-01`;
    const nextMonth =
      month === 12
        ? `${year + 1}-01-01`
        : `${year}-${String(month + 1).padStart(2, '0')}-01`;
    const from = firstInstantOfLocalDate(startDate, formatter);
    const to = firstInstantOfLocalDate(nextMonth, formatter);
    const days = new Map(
      Array.from({ length: daysInMonth }, (_, index) => {
        const date = `${requestedMonth}-${String(index + 1).padStart(2, '0')}`;
        return [date, emptyMonthlyDay(date)];
      }),
    );

    const completions = db
      .prepare(
        `SELECT c.completed_at, re.scheduled_at
         FROM completions c
         LEFT JOIN reminder_events re
           ON re.id = c.reminder_event_id AND re.user_id = c.user_id
         WHERE c.user_id = ? AND c.completed_at >= ? AND c.completed_at < ?`,
      )
      .all(request.auth.userId, from.toISOString(), to.toISOString());
    for (const completion of completions) {
      const day = days.get(localDateKey(new Date(completion.completed_at), formatter));
      if (!day) continue;
      day.completed += 1;
      if (
        completion.scheduled_at &&
        completion.completed_at > completion.scheduled_at
      ) {
        day.late += 1;
      }
    }

    const scheduledEvents = db
      .prepare(
        `SELECT re.scheduled_at, re.skipped_at, c.completed_at
         FROM reminder_events re
         LEFT JOIN completions c
           ON c.reminder_event_id = re.id AND c.user_id = re.user_id
         WHERE re.user_id = ? AND re.scheduled_at >= ? AND re.scheduled_at < ?`,
      )
      .all(request.auth.userId, from.toISOString(), to.toISOString());
    const now = new Date();
    for (const event of scheduledEvents) {
      const day = days.get(localDateKey(new Date(event.scheduled_at), formatter));
      if (!day || event.completed_at) continue;
      if (event.skipped_at) {
        day.skipped += 1;
      } else if (new Date(event.scheduled_at) < now) {
        day.missed += 1;
      } else {
        day.pending += 1;
      }
    }

    const ledger = db
      .prepare(
        `SELECT created_at, delta_xp FROM xp_ledger
         WHERE user_id = ? AND created_at >= ? AND created_at < ?`,
      )
      .all(request.auth.userId, from.toISOString(), to.toISOString());
    for (const entry of ledger) {
      const day = days.get(localDateKey(new Date(entry.created_at), formatter));
      if (!day) continue;
      const delta = Number(entry.delta_xp);
      day.points += delta;
      if (delta > 0) day.xpEarned += delta;
      if (delta < 0) day.xpReversed += Math.abs(delta);
    }

    const daily = [...days.values()];
    const summary = daily.reduce(
      (total, day) => {
        total.completedCount += day.completed;
        total.missedCount += day.missed;
        total.skippedCount += day.skipped;
        total.pendingCount += day.pending;
        total.lateCount += day.late;
        total.points += day.points;
        total.xpEarned += day.xpEarned;
        total.xpReversed += day.xpReversed;
        return total;
      },
      {
        completedCount: 0,
        missedCount: 0,
        skippedCount: 0,
        pendingCount: 0,
        lateCount: 0,
        points: 0,
        xpEarned: 0,
        xpReversed: 0,
      },
    );

    response.status(200).json({
      data: {
        month: requestedMonth,
        timezone,
        from: from.toISOString(),
        to: to.toISOString(),
        summary,
        days: daily,
      },
    });
  });

  router.get('/', async (request, response) => {
    const completions = db
      .prepare(
        `SELECT completed_at FROM completions
         WHERE user_id = ?`,
      )
      .all(request.auth.userId);
    const missed = db
      .prepare(
        `SELECT COUNT(*) AS missed_count
         FROM reminder_events
         WHERE user_id = ? AND status NOT IN ('completed', 'cancelled')
           AND skipped_at IS NULL
           AND scheduled_at < ?`,
      )
      .get(request.auth.userId, new Date().toISOString());
    const skipped = db
      .prepare(
        'SELECT COUNT(*) AS skipped_count FROM reminder_events WHERE user_id = ? AND skipped_at IS NOT NULL',
      )
      .get(request.auth.userId);
    const late = db
      .prepare(
        `SELECT COUNT(*) AS late_count
         FROM completions c
         JOIN reminder_events re
           ON re.id = c.reminder_event_id AND re.user_id = c.user_id
         WHERE c.user_id = ? AND c.completed_at > re.scheduled_at`,
      )
      .get(request.auth.userId);
    const xp = db
      .prepare(
        'SELECT COALESCE(SUM(delta_xp), 0) AS points FROM xp_ledger WHERE user_id = ?',
      )
      .get(request.auth.userId);
    const proofCount = db
      .prepare('SELECT COUNT(*) AS proof_count FROM proof_metadata WHERE user_id = ?')
      .get(request.auth.userId);

    const now = new Date();
    const completed = completions.map((row) => new Date(row.completed_at));

    const activeDays = new Set(completed.map(dateKey));
    const weeklyCounts = [];
    for (let offset = 6; offset >= 0; offset -= 1) {
      const day = new Date(
        Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
      );
      day.setUTCDate(day.getUTCDate() - offset);
      const key = dateKey(day);
      weeklyCounts.push({
        date: key,
        count: completed.filter((value) => dateKey(value) === key).length,
      });
    }

    response.status(200).json({
      data: {
        completedCount: completed.length,
        missedCount: Number(missed?.missed_count ?? 0),
        skippedCount: Number(skipped?.skipped_count ?? 0),
        lateCount: Number(late?.late_count ?? 0),
        points: Number(xp?.points ?? 0),
        streak: calculateStreak(activeDays, now),
        proofCount: Number(proofCount?.proof_count ?? 0),
        weeklyCounts,
      },
    });
  });

  return router;
}
