export class ApiError extends Error {
  constructor(statusCode, code, message, { details, cause } = {}) {
    super(message, cause ? { cause } : undefined);
    this.name = 'ApiError';
    this.statusCode = statusCode;
    this.code = code;
    if (details !== undefined) {
      this.details = details;
    }
  }

  static badRequest(message, details) {
    return new ApiError(400, 'VALIDATION_ERROR', message, { details });
  }

  static unauthorized(message = 'Authentication is required.') {
    return new ApiError(401, 'UNAUTHORIZED', message);
  }

  static forbidden(message = 'You do not have permission to perform this action.') {
    return new ApiError(403, 'FORBIDDEN', message);
  }

  static notFound(message = 'The requested resource was not found.') {
    return new ApiError(404, 'NOT_FOUND', message);
  }

  static conflict(message, code = 'CONFLICT') {
    return new ApiError(409, code, message);
  }

  static payloadTooLarge(message = 'The uploaded payload exceeds the allowed limit.') {
    return new ApiError(413, 'PAYLOAD_TOO_LARGE', message);
  }

  static serviceUnavailable(message = 'Service temporarily unavailable.', cause) {
    return new ApiError(503, 'SERVICE_UNAVAILABLE', message, { cause });
  }
}
