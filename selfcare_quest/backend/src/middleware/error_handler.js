export function notFoundHandler(_request, response) {
  response.status(404).json({
    error: {
      code: 'NOT_FOUND',
      message: 'The requested resource was not found.',
    },
  });
}

export function errorHandler(error, _request, response, _next) {
  console.error(error);
  response.status(error.statusCode ?? 500).json({
    error: {
      code: error.code ?? 'INTERNAL_SERVER_ERROR',
      message:
        error.statusCode && error.statusCode < 500
          ? error.message
          : 'An unexpected error occurred.',
    },
  });
}
