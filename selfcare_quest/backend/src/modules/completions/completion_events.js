export function appendCompletionEvent(db, {
  userId,
  activityId,
  reminderEventId = null,
  completionId = null,
  eventType,
  completionMethod = null,
  occurredAt,
  scheduledAt = null,
  idempotencyKey,
}) {
  db.prepare(
    `INSERT INTO completion_events
       (user_id, activity_id, reminder_event_id, completion_id, event_type,
        completion_method, occurred_at, scheduled_at, idempotency_key)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  ).run(
    userId,
    activityId,
    reminderEventId,
    completionId,
    eventType,
    completionMethod,
    occurredAt,
    scheduledAt,
    idempotencyKey,
  );
}
