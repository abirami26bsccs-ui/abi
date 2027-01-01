const localPartsFormatters = new Map();

function formatterFor(timezone) {
  let formatter = localPartsFormatters.get(timezone);
  if (formatter == null) {
    formatter = new Intl.DateTimeFormat('en-CA', {
      timeZone: timezone,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hourCycle: 'h23',
    });
    localPartsFormatters.set(timezone, formatter);
  }
  return formatter;
}

function localParts(date, formatter) {
  return Object.fromEntries(
    formatter
      .formatToParts(date)
      .filter((part) => part.type !== 'literal')
      .map((part) => [part.type, Number(part.value)]),
  );
}

function localTimestamp(parts) {
  return Date.UTC(
    parts.year,
    parts.month - 1,
    parts.day,
    parts.hour,
    parts.minute,
    parts.second,
  );
}

function instantForLocalTime(target, timezone, after) {
  const formatter = formatterFor(timezone);
  const nominal = localTimestamp(target);
  const offsets = new Set();
  for (let delta = -36; delta <= 36; delta += 3) {
    const sample = new Date(nominal + delta * 60 * 60 * 1000);
    offsets.add(localTimestamp(localParts(sample, formatter)) - sample.getTime());
  }

  const candidates = [...offsets]
    .map((offset) => new Date(nominal - offset))
    .filter((candidate) => candidate > after)
    .map((candidate) => ({ candidate, parts: localParts(candidate, formatter) }))
    .filter(
      ({ parts }) =>
        parts.year === target.year &&
        parts.month === target.month &&
        parts.day === target.day,
    );
  const exact = candidates
    .filter(
      ({ parts }) =>
        parts.hour === target.hour &&
        parts.minute === target.minute &&
        parts.second === target.second,
    )
    .sort((a, b) => a.candidate - b.candidate)[0];
  if (exact != null) return exact.candidate;

  const targetMinute = target.hour * 60 + target.minute;
  const afterGap = candidates
    .filter(({ parts }) => parts.hour * 60 + parts.minute > targetMinute)
    .sort((a, b) => {
      const aMinute = a.parts.hour * 60 + a.parts.minute;
      const bMinute = b.parts.hour * 60 + b.parts.minute;
      return aMinute - bMinute || a.candidate - b.candidate;
    })[0];
  return afterGap?.candidate ?? null;
}

export function nextOccurrence(afterValue, recurrenceRule, timezone) {
  if (!['daily', 'weekdays', 'weekly'].includes(recurrenceRule)) return null;
  const after = new Date(afterValue);
  if (Number.isNaN(after.getTime())) {
    throw new TypeError('The schedule occurrence must be a valid date.');
  }

  const formatter = formatterFor(timezone);
  const current = localParts(after, formatter);
  const currentDay = new Date(
    Date.UTC(current.year, current.month - 1, current.day),
  );
  const weeklyDay = currentDay.getUTCDay();

  for (let dayOffset = 1; dayOffset <= 7; dayOffset += 1) {
    const date = new Date(currentDay);
    date.setUTCDate(date.getUTCDate() + dayOffset);
    const weekday = date.getUTCDay();
    if (
      recurrenceRule === 'weekdays' &&
      (weekday === 0 || weekday === 6)
    ) {
      continue;
    }
    if (recurrenceRule === 'weekly' && weekday !== weeklyDay) continue;

    const target = {
      ...current,
      year: date.getUTCFullYear(),
      month: date.getUTCMonth() + 1,
      day: date.getUTCDate(),
    };
    const occurrence = instantForLocalTime(target, timezone, after);
    if (occurrence != null) return occurrence;
  }
  return null;
}

export function ensureUpcomingOccurrences(db, userId, now = new Date()) {
  const horizon = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
  const schedules = db
    .prepare(
      `SELECT s.id, s.activity_id, s.user_id, s.recurrence_rule, s.timezone,
              s.next_fire_at
       FROM schedules s
       JOIN activities a ON a.id = s.activity_id AND a.user_id = s.user_id
       WHERE s.user_id = ? AND s.is_enabled = 1
         AND s.recurrence_rule != 'once' AND a.activity_type = 'reminder'`,
    )
    .all(userId);

  for (const schedule of schedules) {
    const scheduledFor =
      schedule.next_fire_at ??
      db
        .prepare('SELECT scheduled_for FROM schedules WHERE id = ?')
        .get(schedule.id).scheduled_for;
    let nextFireAt = schedule.next_fire_at
      ? new Date(schedule.next_fire_at).toISOString()
      : nextOccurrence(
          scheduledFor,
          schedule.recurrence_rule,
          schedule.timezone,
        )?.toISOString();
    let generated = 0;
    while (
      nextFireAt != null &&
      new Date(nextFireAt) <= horizon &&
      generated < 400
    ) {
      db.prepare(
        `INSERT OR IGNORE INTO reminder_events
           (schedule_id, activity_id, user_id, scheduled_at)
         VALUES (?, ?, ?, ?)`,
      ).run(
        schedule.id,
        schedule.activity_id,
        schedule.user_id,
        nextFireAt,
      );
      const following = nextOccurrence(
        nextFireAt,
        schedule.recurrence_rule,
        schedule.timezone,
      );
      nextFireAt = following?.toISOString();
      generated += 1;
    }
    db.prepare(
      `UPDATE schedules
       SET next_fire_at = ?,
           updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
       WHERE id = ? AND user_id = ?`,
    ).run(nextFireAt ?? null, schedule.id, userId);
  }
}
