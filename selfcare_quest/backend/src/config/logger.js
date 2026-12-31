const levelWeights = Object.freeze({
  debug: 10,
  info: 20,
  warn: 30,
  error: 40,
  silent: 99,
});

export function createLogger({ level = 'info', stream = process.stdout } = {}) {
  const threshold = levelWeights[level] ?? levelWeights.info;

  function write(entryLevel, message, metadata = {}) {
    if ((levelWeights[entryLevel] ?? 99) < threshold) return;
    const record = {
      timestamp: new Date().toISOString(),
      level: entryLevel,
      message,
      ...metadata,
    };
    stream.write(`${JSON.stringify(record)}\n`);
  }

  return Object.freeze({
    debug: (message, metadata) => write('debug', message, metadata),
    info: (message, metadata) => write('info', message, metadata),
    warn: (message, metadata) => write('warn', message, metadata),
    error: (message, metadata) => write('error', message, metadata),
  });
}
