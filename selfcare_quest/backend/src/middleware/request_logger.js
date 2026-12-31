import { randomUUID } from 'node:crypto';

export function createRequestLogger(logger) {
  return function requestLogger(request, response, next) {
    const incomingId = request.get('x-request-id');
    const requestId =
      incomingId && /^[a-zA-Z0-9._-]{1,64}$/.test(incomingId)
        ? incomingId
        : randomUUID();
    const startedAt = process.hrtime.bigint();

    request.id = requestId;
    response.setHeader('X-Request-Id', requestId);

    response.on('finish', () => {
      const durationMs = Number(process.hrtime.bigint() - startedAt) / 1e6;
      const level =
        response.statusCode >= 500
          ? 'error'
          : response.statusCode >= 400
            ? 'warn'
            : 'info';

      logger[level]('http_request', {
        requestId,
        method: request.method,
        path: request.originalUrl.split('?')[0],
        statusCode: response.statusCode,
        durationMs: Math.round(durationMs * 100) / 100,
      });
    });

    next();
  };
}
