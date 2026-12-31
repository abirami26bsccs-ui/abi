import { randomBytes, scrypt as scryptCallback, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const scrypt = promisify(scryptCallback);
const keyLength = 64;
const defaultCost = 16384;
const defaultBlockSize = 8;
const defaultParallelism = 1;

export async function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const derived = await scrypt(password, salt, keyLength, {
    N: defaultCost,
    r: defaultBlockSize,
    p: defaultParallelism,
  });
  return [
    'scrypt',
    defaultCost,
    defaultBlockSize,
    defaultParallelism,
    salt,
    Buffer.from(derived).toString('hex'),
  ].join('$');
}

export async function verifyPassword(password, storedHash) {
  if (typeof password !== 'string' || typeof storedHash !== 'string') {
    return false;
  }

  let salt;
  let keyHex;
  let options = {};

  if (storedHash.startsWith('scrypt$')) {
    const parts = storedHash.split('$');
    if (parts.length !== 6) return false;
    const cost = Number(parts[1]);
    const blockSize = Number(parts[2]);
    const parallelism = Number(parts[3]);
    if (
      !Number.isInteger(cost) ||
      !Number.isInteger(blockSize) ||
      !Number.isInteger(parallelism)
    ) {
      return false;
    }
    salt = parts[4];
    keyHex = parts[5];
    options = { N: cost, r: blockSize, p: parallelism };
  } else if (storedHash.includes(':')) {
    [salt, keyHex] = storedHash.split(':');
  } else {
    return false;
  }

  if (!salt || !keyHex || !/^[0-9a-f]+$/i.test(keyHex)) {
    return false;
  }

  const expected = Buffer.from(keyHex, 'hex');
  const actual = Buffer.from(
    await scrypt(password, salt, expected.length, options),
  );
  if (expected.length !== actual.length) return false;
  return timingSafeEqual(expected, actual);
}
