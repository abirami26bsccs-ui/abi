import { once } from 'node:events';
import { mkdir, rm } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { createApp } from '../src/app.js';
import { createLogger } from '../src/config/logger.js';
import {
  initializeDatabase,
  openDatabase,
} from '../src/database/database.js';

const testDirectory = path.dirname(fileURLToPath(import.meta.url));
const artifactsDirectory = path.join(testDirectory, '.artifacts');

export async function startTestServer(options = {}) {
  const db = openDatabase(':memory:');
  await initializeDatabase(db);
  const storageRoot = path.join(artifactsDirectory, randomUUID());
  await mkdir(storageRoot, { recursive: true });
  const server = createApp({
    db,
    logger: createLogger({ level: 'silent' }),
    proofStorageDir: path.join(storageRoot, 'proofs'),
    ...options,
  }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  return {
    db,
    server,
    baseUrl,
    async close() {
      server.close();
      await once(server, 'close');
      db.close();
      await rm(storageRoot, { recursive: true, force: true });
    },
  };
}

export async function registerUser(baseUrl, {
  displayName = 'Asha',
  email = 'asha@example.com',
  password = 'Password1',
} = {}) {
  const response = await fetch(`${baseUrl}/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ displayName, email, password }),
  });
  const body = await response.json();
  return { response, body };
}

export function authHeaders(token) {
  return {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${token}`,
  };
}
