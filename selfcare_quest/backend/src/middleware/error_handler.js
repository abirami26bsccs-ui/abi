import { ApiError } from '../errors/api_error.js';

export function notFoundHandler(request, _response, next) {
  next(
    ApiError.notFound(
      `Route ${request.method} ${request.originalUrl.split('?')[0]} was not found.`,
    ),
  );
}

function normalizeError(error) {
  if (error instanceof ApiError) return error;

  if (error?.type === 'entity.parse.failed' || error instanceof SyntaxError) {
    return ApiError.badRequest('Request body must be valid JSON.');
  }

  if (error?.type === 'entity.too.large') {
    return ApiError.payloadTooLarge();
  }

  if (error?.code === '23505') {
    return ApiError.conflict('A resource with the same unique value already exists.');
  }

  if (error?.code === '22P02') {
    return ApiError.badRequest('Invalid input format.');
  }

  if (error?.code === '23503') {
    return ApiError.badRequest('Referenced resource does not exist.');
  }

  if (error?.code === '23514') {
    return ApiError.badRequest('Input violated a data constraint.');
  }

  return error;
}

export function createErrorHandler(logger) {
  return function errorHandler(rawError, request, response, _next) {
    const error = normalizeError(rawError);
    const statusCode = error?.statusCode ?? 500;
    const isClientError = statusCode >= 400 && statusCode < 500;
    const code = error?.code ?? 'INTERNAL_SERVER_ERROR';
    const message =
      isClientError || statusCode === 503
        ? error.message
        : 'An unexpected error occurred.';

    if (statusCode >= 500) {
      logger.error('request_error', {
        requestId: request.id,
        code,
        statusCode,
        error: rawError?.message,
        cause: rawError?.cause?.message,
      });
    }

    const payload = {
      error: {
        code,
        message,
        ...(request.id ? { requestId: request.id } : {}),
        ...(isClientError && error?.details ? { details: error.details } : {}),
      },
    };

    response.status(statusCode).json(payload);
  };
}
