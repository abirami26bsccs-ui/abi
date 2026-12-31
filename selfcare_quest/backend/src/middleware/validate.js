import { ApiError } from '../errors/api_error.js';

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function ensureObjectBody(body) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object.');
  }
  return body;
}

export function parsePositiveInt(raw, fieldName = 'id') {
  const value = Number(raw);
  if (!Number.isInteger(value) || value <= 0) {
    throw ApiError.badRequest(`Invalid ${fieldName}.`, [
      { field: fieldName, message: 'Must be a positive integer.' },
    ]);
  }
  return value;
}

export function requireNonEmptyString(value, fieldName, { maxLength = 160 } = {}) {
  if (typeof value !== 'string') {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be a string.' },
    ]);
  }
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must not be empty.' },
    ]);
  }
  if (trimmed.length > maxLength) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: `Must be at most ${maxLength} characters.` },
    ]);
  }
  return trimmed;
}

export function requireEmail(value, fieldName = 'email') {
  const normalized = requireNonEmptyString(value, fieldName, {
    maxLength: 254,
  }).toLowerCase();
  if (!emailPattern.test(normalized)) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be a valid email address.' },
    ]);
  }
  return normalized;
}

export function requirePassword(value, fieldName = 'password') {
  if (typeof value !== 'string' || value.length < 8) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be at least 8 characters.' },
    ]);
  }
  if (value.length > 128) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be at most 128 characters.' },
    ]);
  }
  return value;
}

export function requireIsoDate(value, fieldName) {
  if (typeof value !== 'string') {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be an ISO-8601 date string.' },
    ]);
  }
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be a valid ISO-8601 timestamp.' },
    ]);
  }
  return parsed;
}

export function requireDateOnly(value, fieldName) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be formatted as YYYY-MM-DD.' },
    ]);
  }
  return value;
}

export function requireBoolean(value, fieldName) {
  if (typeof value !== 'boolean') {
    throw ApiError.badRequest('Validation failed.', [
      { field: fieldName, message: 'Must be a boolean.' },
    ]);
  }
  return value;
}
