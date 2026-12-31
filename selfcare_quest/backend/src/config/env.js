import path from 'node:path';
import { fileURLToPath } from 'node:url';

const validNodeEnvs = new Set(['development', 'test', 'production']);
const validLogLevels = new Set(['debug', 'info', 'warn', 'error', 'silent']);

export function loadEnv(source = process.env) {
  const port = Number(source.PORT ?? 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be an integer between 1 and 65535.');
  }

  const nodeEnv = source.NODE_ENV ?? 'development';
  if (!validNodeEnvs.has(nodeEnv)) {
    throw new Error('NODE_ENV must be development, test, or production.');
  }

  const databaseUrl = source.DATABASE_URL;
  if (!databaseUrl) {
    throw new Error('DATABASE_URL is required.');
  }

  const logLevel = (
    source.LOG_LEVEL ?? (nodeEnv === 'test' ? 'silent' : 'info')
  ).toLowerCase();
  if (!validLogLevels.has(logLevel)) {
    throw new Error(
      'LOG_LEVEL must be one of debug, info, warn, error, or silent.',
    );
  }

  const accessTokenTtlMinutes = Number(source.ACCESS_TOKEN_TTL_MINUTES ?? 15);
  if (
    !Number.isInteger(accessTokenTtlMinutes) ||
    accessTokenTtlMinutes < 1 ||
    accessTokenTtlMinutes > 1440
  ) {
    throw new Error(
      'ACCESS_TOKEN_TTL_MINUTES must be an integer between 1 and 1440.',
    );
  }

  const refreshTokenTtlDays = Number(
    source.REFRESH_TOKEN_TTL_DAYS ?? source.SESSION_TTL_DAYS ?? 30,
  );
  if (
    !Number.isInteger(refreshTokenTtlDays) ||
    refreshTokenTtlDays < 1 ||
    refreshTokenTtlDays > 365
  ) {
    throw new Error(
      'REFRESH_TOKEN_TTL_DAYS must be an integer between 1 and 365.',
    );
  }

  const resetTokenTtlMinutes = Number(source.RESET_TOKEN_TTL_MINUTES ?? 30);
  if (
    !Number.isInteger(resetTokenTtlMinutes) ||
    resetTokenTtlMinutes < 5 ||
    resetTokenTtlMinutes > 180
  ) {
    throw new Error(
      'RESET_TOKEN_TTL_MINUTES must be an integer between 5 and 180.',
    );
  }

  const defaultProofDir = fileURLToPath(
    new URL('../../storage/proofs', import.meta.url),
  );
  const proofStorageDir = source.PROOF_STORAGE_DIR
    ? path.resolve(source.PROOF_STORAGE_DIR)
    : defaultProofDir;

  const corsOrigins = (source.CORS_ORIGINS ?? '')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);

  return Object.freeze({
    port,
    nodeEnv,
    databaseUrl,
    logLevel,
    accessTokenTtlMinutes,
    refreshTokenTtlDays,
    resetTokenTtlMinutes,
    proofStorageDir,
    corsOrigins: new Set(corsOrigins),
  });
}

export const env = loadEnv();
