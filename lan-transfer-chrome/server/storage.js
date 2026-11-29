'use strict';

const fsp = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const {
  MAX_TEXT_ITEMS,
  RECORD_ID_PATTERN,
  TOKEN_PATTERN,
  normalizeFileName,
  extensionMimeType
} = require('./config');

async function ensureDirectory(directory) {
  await fsp.mkdir(directory, { recursive: true, mode: 0o700 });
}

async function writeFileAtomic(filePath, content, mode = 0o600) {
  const tempPath = `${filePath}.${crypto.randomBytes(6).toString('hex')}.tmp`;
  try {
    await fsp.writeFile(tempPath, content, { mode });
    await fsp.rename(tempPath, filePath);
  } catch (error) {
    await fsp.rm(tempPath, { force: true });
    throw error;
  }
}

async function cleanupTempFiles(directory) {
  const entries = await fsp.readdir(directory);
  await Promise.all(
    entries
      .filter((name) => name.endsWith('.tmp'))
      .map((name) => fsp.rm(path.join(directory, name), { force: true }))
  );
}

async function unlinkIfPresent(filePath) {
  try {
    await fsp.unlink(filePath);
    return true;
  } catch (error) {
    if (error.code === 'ENOENT') return false;
    throw error;
  }
}

async function readOrCreateShareToken(dataDir) {
  const tokenPath = path.join(dataDir, '.share-token');
  try {
    const token = (await fsp.readFile(tokenPath, 'utf8')).trim();
    if (TOKEN_PATTERN.test(token)) return token;
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
  }

  const token = crypto.randomBytes(32).toString('base64url');
  await writeFileAtomic(tokenPath, `${token}\n`, 0o600);
  return token;
}

async function createStorage(dataDir) {
  const root = dataDir || path.join(os.homedir(), '.lan-transfer');
  const filesDir = path.join(root, 'files');
  const metadataDir = path.join(root, 'metadata');
  const textsDir = path.join(root, 'texts');

  await ensureDirectory(root);
  await ensureDirectory(filesDir);
  await ensureDirectory(metadataDir);
  await ensureDirectory(textsDir);

  const token = await readOrCreateShareToken(root);
  await Promise.all([
    cleanupTempFiles(root),
    cleanupTempFiles(filesDir),
    cleanupTempFiles(metadataDir),
    cleanupTempFiles(textsDir)
  ]);

  let lastTextTimestampMs = 0;
  let textSequence = 0;
  let textMutationChain = Promise.resolve();

  function enqueueTextMutation(task) {
    const next = textMutationChain.then(task, task);
    textMutationChain = next.then(() => undefined, () => undefined);
    return next;
  }

  async function getRecord(id) {
    if (!RECORD_ID_PATTERN.test(id)) return null;
    try {
      const metadata = JSON.parse(await fsp.readFile(path.join(metadataDir, `${id}.json`), 'utf8'));
      const stats = await fsp.stat(path.join(filesDir, `${id}.bin`));
      return { ...metadata, size: stats.size };
    } catch (error) {
      if (error.code === 'ENOENT' || error instanceof SyntaxError) return null;
      throw error;
    }
  }

  async function listRecords() {
    const names = await fsp.readdir(metadataDir);
    const records = await Promise.all(
      names
        .filter((name) => /^[a-f0-9]{24}\.json$/.test(name))
        .map((name) => getRecord(name.slice(0, -5)))
    );
    return records
      .filter(Boolean)
      .sort((left, right) => right.createdAt.localeCompare(left.createdAt) || right.id.localeCompare(left.id));
  }

  async function addRecord({ name, mime, tempPath, size }) {
    const id = crypto.randomBytes(12).toString('hex');
    const storedPath = path.join(filesDir, `${id}.bin`);
    const metadataPath = path.join(metadataDir, `${id}.json`);
    const normalizedName = normalizeFileName(name);
    const record = {
      id,
      name: normalizedName,
      size,
      mime: mime || extensionMimeType(normalizedName),
      createdAt: new Date().toISOString()
    };

    await fsp.rename(tempPath, storedPath);
    try {
      await writeFileAtomic(metadataPath, `${JSON.stringify(record, null, 2)}\n`, 0o600);
    } catch (error) {
      await fsp.rm(storedPath, { force: true });
      throw error;
    }
    return record;
  }

  async function removeRecord(id) {
    if (!RECORD_ID_PATTERN.test(id)) return false;
    const [removedData, removedMeta] = await Promise.all([
      unlinkIfPresent(path.join(filesDir, `${id}.bin`)),
      unlinkIfPresent(path.join(metadataDir, `${id}.json`))
    ]);
    return removedData || removedMeta;
  }

  async function clearRecords() {
    const [fileNames, metaNames] = await Promise.all([
      fsp.readdir(filesDir),
      fsp.readdir(metadataDir)
    ]);
    const ids = new Set();
    for (const name of fileNames) {
      if (/^[a-f0-9]{24}\.bin$/.test(name)) ids.add(name.slice(0, -4));
    }
    for (const name of metaNames) {
      if (/^[a-f0-9]{24}\.json$/.test(name)) ids.add(name.slice(0, -5));
    }
    const results = await Promise.all(Array.from(ids, (id) => removeRecord(id)));
    return results.filter(Boolean).length;
  }

  function filePath(id) {
    return path.join(filesDir, `${id}.bin`);
  }

  async function getTextRecord(id) {
    if (!RECORD_ID_PATTERN.test(id)) return null;

    const jsonPath = path.join(textsDir, `${id}.json`);
    try {
      const parsed = JSON.parse(await fsp.readFile(jsonPath, 'utf8'));
      if (typeof parsed.text === 'string') {
        const createdAtMs = Number.isFinite(parsed.createdAtMs)
          ? parsed.createdAtMs
          : (Date.parse(parsed.createdAt) || Number.parseInt(id.slice(0, 8), 16) * 1000);
        const seq = Number.isInteger(parsed.seq) ? parsed.seq : 0;
        return {
          id,
          text: parsed.text,
          createdAt: new Date(createdAtMs).toISOString(),
          createdAtMs,
          seq
        };
      }
    } catch (error) {
      if (error.code !== 'ENOENT' && !(error instanceof SyntaxError)) throw error;
    }

    const legacyPath = path.join(textsDir, `${id}.txt`);
    try {
      const [text, stats] = await Promise.all([
        fsp.readFile(legacyPath, 'utf8'),
        fsp.stat(legacyPath)
      ]);
      const createdAtMs = stats.birthtimeMs || stats.ctimeMs || Number.parseInt(id.slice(0, 8), 16) * 1000;
      return {
        id,
        text,
        createdAt: new Date(createdAtMs).toISOString(),
        createdAtMs,
        seq: 0
      };
    } catch (error) {
      if (error.code === 'ENOENT') return null;
      throw error;
    }
  }

  async function listTextRecords() {
    const names = await fsp.readdir(textsDir);
    const ids = new Set();
    for (const name of names) {
      if (/^[a-f0-9]{24}\.json$/.test(name)) ids.add(name.slice(0, -5));
      else if (/^[a-f0-9]{24}\.txt$/.test(name)) ids.add(name.slice(0, -4));
    }

    const records = await Promise.all(Array.from(ids, (id) => getTextRecord(id)));
    return records
      .filter(Boolean)
      .sort((left, right) => (right.createdAtMs - left.createdAtMs)
        || (right.seq - left.seq)
        || right.id.localeCompare(left.id));
  }

  async function removeTextRecordInternal(id) {
    if (!RECORD_ID_PATTERN.test(id)) return false;
    const [removedJson, removedLegacy] = await Promise.all([
      unlinkIfPresent(path.join(textsDir, `${id}.json`)),
      unlinkIfPresent(path.join(textsDir, `${id}.txt`))
    ]);
    return removedJson || removedLegacy;
  }

  async function pruneTextRecordsInternal() {
    const records = await listTextRecords();
    const stale = records.slice(MAX_TEXT_ITEMS);
    if (stale.length === 0) return;
    await Promise.all(stale.map((record) => removeTextRecordInternal(record.id)));
  }

  async function addText(text) {
    return enqueueTextMutation(async () => {
      const now = Date.now();
      if (now <= lastTextTimestampMs) {
        textSequence += 1;
      } else {
        lastTextTimestampMs = now;
        textSequence = 0;
      }
      const createdAtMs = lastTextTimestampMs;
      const seq = textSequence;
      const id = `${Math.floor(createdAtMs / 1000).toString(16).padStart(8, '0')}${crypto.randomBytes(8).toString('hex')}`;
      const record = {
        id,
        text,
        createdAt: new Date(createdAtMs).toISOString(),
        createdAtMs,
        seq
      };

      await writeFileAtomic(path.join(textsDir, `${id}.json`), `${JSON.stringify(record)}\n`, 0o600);
      await pruneTextRecordsInternal();
      return record;
    });
  }

  async function removeTextRecord(id) {
    return enqueueTextMutation(() => removeTextRecordInternal(id));
  }

  async function clearTextRecords() {
    return enqueueTextMutation(async () => {
      const names = await fsp.readdir(textsDir);
      const ids = new Set();
      for (const name of names) {
        if (/^[a-f0-9]{24}\.json$/.test(name)) ids.add(name.slice(0, -5));
        else if (/^[a-f0-9]{24}\.txt$/.test(name)) ids.add(name.slice(0, -4));
      }
      const results = await Promise.all(Array.from(ids, (id) => removeTextRecordInternal(id)));
      return results.filter(Boolean).length;
    });
  }

  return {
    root,
    filesDir,
    metadataDir,
    textsDir,
    token,
    getRecord,
    listRecords,
    addRecord,
    removeRecord,
    clearRecords,
    filePath,
    getTextRecord,
    listTextRecords,
    addText,
    removeTextRecord,
    clearTextRecords
  };
}

module.exports = {
  createStorage
};
