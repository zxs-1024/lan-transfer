'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fsp = require('node:fs/promises');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const { Readable } = require('node:stream');
const {
  startServer,
  createStorage,
  createRequestHandler,
  normalizeFileName,
  getLanAddresses,
  parseByteRange
} = require('../server/app');
const { isLoopback, isPrivateIpv4 } = require('../server/network');

const EXT_ORIGIN = 'chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const DIRECT_AGENT = new http.Agent({ keepAlive: false, proxyEnv: {} });

async function makeTestServer() {
  const dataDir = await fsp.mkdtemp(path.join(os.tmpdir(), 'lan-transfer-test-'));
  const instance = await startServer({ host: '127.0.0.1', port: 0, dataDir });
  return {
    ...instance,
    dataDir,
    async cleanup() {
      await instance.close();
      await fsp.rm(dataDir, { recursive: true, force: true });
    }
  };
}

function request(instance, requestPath, options = {}) {
  return new Promise((resolve, reject) => {
    const requestOptions = {
      host: '127.0.0.1',
      port: instance.port,
      path: requestPath,
      method: options.method || 'GET',
      headers: options.headers || {},
      agent: DIRECT_AGENT
    };
    const req = http.request(requestOptions, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => {
        const body = Buffer.concat(chunks);
        resolve({
          status: res.statusCode,
          headers: res.headers,
          body,
          json() {
            return JSON.parse(body.toString('utf8'));
          }
        });
      });
    });
    req.on('error', reject);
    if (options.body !== undefined) req.end(options.body);
    else req.end();
  });
}

function invokeHandlerDirectly(handler, { method = 'GET', url = '/api/info', remoteAddress = '127.0.0.1', headers = {} }) {
  return new Promise((resolve, reject) => {
    const req = Readable.from([]);
    req.method = method;
    req.url = url;
    req.headers = headers;
    req.socket = { remoteAddress };

    const responseHeaders = {};
    let statusCode = 200;
    const chunks = [];
    const res = {
      headersSent: false,
      setHeader(name, value) {
        responseHeaders[name.toLowerCase()] = value;
      },
      writeHead(status, extra = {}) {
        statusCode = status;
        res.headersSent = true;
        for (const [key, value] of Object.entries(extra)) {
          responseHeaders[key.toLowerCase()] = value;
        }
      },
      end(chunk) {
        if (chunk) chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk));
        const body = Buffer.concat(chunks);
        resolve({
          status: statusCode,
          headers: responseHeaders,
          body,
          json() {
            return JSON.parse(body.toString('utf8'));
          }
        });
      },
      destroy() {
        resolve({ status: statusCode, headers: responseHeaders, body: Buffer.concat(chunks) });
      }
    };

    Promise.resolve(handler(req, res)).catch(reject);
  });
}

test('uploads, lists and downloads a file without changing its contents', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());
  const contents = Buffer.from('hello from LAN Transfer');

  const upload = await request(instance, '/api/files?name=%E6%B5%8B%E8%AF%95.txt', {
    method: 'POST',
    headers: {
      Origin: EXT_ORIGIN,
      'Content-Type': 'text/plain',
      'X-File-Type': 'text/plain'
    },
    body: contents
  });
  assert.equal(upload.status, 201);
  const uploaded = upload.json().file;
  assert.equal(uploaded.name, '测试.txt');
  assert.equal(uploaded.size, contents.length);

  const list = await request(instance, '/api/files', { headers: { Origin: EXT_ORIGIN } });
  assert.equal(list.status, 200);
  assert.equal(list.headers['access-control-allow-origin'], EXT_ORIGIN);
  assert.equal(list.headers['x-content-type-options'], 'nosniff');
  assert.equal(list.headers['x-frame-options'], 'DENY');
  assert.equal(list.json().files.length, 1);
  assert.equal(list.json().files[0].id, uploaded.id);

  const download = await request(instance, uploaded.downloadUrl);
  assert.equal(download.status, 200);
  assert.equal(download.headers['accept-ranges'], 'bytes');
  assert.match(download.headers['content-disposition'], /filename\*=UTF-8''/);
  assert.deepEqual(download.body, contents);
});

test('serves the phone page with query params, shared scripts, byte ranges, and HEAD', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());
  const body = Buffer.from('0123456789');
  const upload = await request(instance, '/api/files?name=numbers.bin', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN },
    body
  });
  const file = upload.json().file;

  const page = await request(instance, `/s/${instance.token}/?lang=zh`);
  assert.equal(page.status, 200);
  assert.match(page.headers['content-type'], /^text\/html/);
  assert.match(page.headers['content-security-policy'], /default-src 'self'/);
  assert.equal(page.headers['x-frame-options'], 'DENY');
  assert.match(page.body.toString(), /<html lang="en">/);
  assert.match(page.body.toString(), /Content is ready/);
  assert.doesNotMatch(page.body.toString(), /__SHARE_TOKEN__/);
  assert.match(page.body.toString(), new RegExp(`/s/${instance.token}/i18n\\.js`));
  assert.match(page.body.toString(), new RegExp(`/s/${instance.token}/shared-ui\\.js`));
  assert.match(page.body.toString(), new RegExp(`/s/${instance.token}/share\\.js`));

  const pageHead = await request(instance, `/s/${instance.token}/`, { method: 'HEAD' });
  assert.equal(pageHead.status, 200);
  assert.equal(pageHead.body.length, 0);
  assert.ok(Number(pageHead.headers['content-length']) > 0);

  const shareScript = await request(instance, `/s/${instance.token}/share.js`);
  assert.equal(shareScript.status, 200);
  assert.match(shareScript.headers['content-type'], /^text\/javascript/);
  assert.match(shareScript.body.toString(), new RegExp(`const TOKEN = '${instance.token}'`));
  assert.doesNotMatch(shareScript.body.toString(), /__SHARE_TOKEN__/);

  const shareTranslations = await request(instance, `/s/${instance.token}/i18n.js`);
  assert.equal(shareTranslations.status, 200);
  assert.match(shareTranslations.body.toString(), /LANGUAGE_STORAGE_KEY/);
  assert.doesNotMatch(shareTranslations.body.toString(), /__SHARE_TOKEN__/);

  const sharedUi = await request(instance, `/s/${instance.token}/shared-ui.js`);
  assert.equal(sharedUi.status, 200);
  assert.match(sharedUi.headers['content-type'], /^text\/javascript/);
  assert.match(sharedUi.body.toString(), /createIconElement/);

  const listing = await request(instance, `/s/${instance.token}/api/files`);
  assert.equal(listing.status, 200);
  assert.equal(listing.json().files[0].name, 'numbers.bin');

  const partial = await request(instance, file.downloadUrl, { headers: { Range: 'bytes=2-5' } });
  assert.equal(partial.status, 206);
  assert.equal(partial.headers['content-range'], 'bytes 2-5/10');
  assert.equal(partial.body.toString(), '2345');

  const openEnded = await request(instance, file.downloadUrl, { headers: { Range: 'bytes=7-' } });
  assert.equal(openEnded.status, 206);
  assert.equal(openEnded.headers['content-range'], 'bytes 7-9/10');
  assert.equal(openEnded.body.toString(), '789');

  const tail = await request(instance, file.downloadUrl, { headers: { Range: 'bytes=-3' } });
  assert.equal(tail.status, 206);
  assert.equal(tail.body.toString(), '789');

  const head = await request(instance, file.downloadUrl, { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(head.body.length, 0);
  assert.equal(head.headers['content-length'], '10');
});

test('supports safe ?inline=1 previews only for allowlisted raster images', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const pngBytes = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const pngUpload = await request(instance, '/api/files?name=photo.png', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'X-File-Type': 'image/png' },
    body: pngBytes
  });
  const pngFile = pngUpload.json().file;

  const defaultDownload = await request(instance, pngFile.downloadUrl);
  assert.equal(defaultDownload.status, 200);
  assert.match(defaultDownload.headers['content-disposition'], /^attachment;/);
  assert.equal(defaultDownload.headers['x-content-type-options'], 'nosniff');

  const inlinePng = await request(instance, `${pngFile.downloadUrl}?inline=1`);
  assert.equal(inlinePng.status, 200);
  assert.match(inlinePng.headers['content-disposition'], /^inline;/);
  assert.equal(inlinePng.headers['x-content-type-options'], 'nosniff');
  assert.equal(inlinePng.headers['cache-control'], 'private, no-store');
  assert.deepEqual(inlinePng.body, pngBytes);

  const inlineRange = await request(instance, `${pngFile.downloadUrl}?inline=1`, {
    headers: { Range: 'bytes=0-3' }
  });
  assert.equal(inlineRange.status, 206);
  assert.match(inlineRange.headers['content-disposition'], /^inline;/);
  assert.deepEqual(inlineRange.body, pngBytes.subarray(0, 4));

  const svgUpload = await request(instance, '/api/files?name=vector.svg', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'X-File-Type': 'image/svg+xml' },
    body: Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"></svg>')
  });
  const svgFile = svgUpload.json().file;
  const svgInlineAttempt = await request(instance, `${svgFile.downloadUrl}?inline=1`);
  assert.equal(svgInlineAttempt.status, 200);
  assert.match(svgInlineAttempt.headers['content-disposition'], /^attachment;/);
  assert.equal(svgInlineAttempt.headers['x-content-type-options'], 'nosniff');

  const htmlUpload = await request(instance, '/api/files?name=page.txt', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'X-File-Type': 'text/plain' },
    body: Buffer.from('plain text')
  });
  const txtFile = htmlUpload.json().file;
  const txtInlineAttempt = await request(instance, `${txtFile.downloadUrl}?inline=1`);
  assert.equal(txtInlineAttempt.status, 200);
  assert.match(txtInlineAttempt.headers['content-disposition'], /^attachment;/);
});

test('handles 0-byte files, unsatisfiable 416 ranges, and 405 method responses', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const emptyUpload = await request(instance, '/api/files?name=empty.txt', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN },
    body: Buffer.alloc(0)
  });
  assert.equal(emptyUpload.status, 201);
  const emptyFile = emptyUpload.json().file;
  assert.equal(emptyFile.size, 0);

  const emptyDownload = await request(instance, emptyFile.downloadUrl);
  assert.equal(emptyDownload.status, 200);
  assert.equal(emptyDownload.headers['content-length'], '0');
  assert.equal(emptyDownload.body.length, 0);

  const emptyRange = await request(instance, emptyFile.downloadUrl, { headers: { Range: 'bytes=0-0' } });
  assert.equal(emptyRange.status, 416);
  assert.equal(emptyRange.headers['content-range'], 'bytes */0');

  const upload = await request(instance, '/api/files?name=ten.bin', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN },
    body: Buffer.from('0123456789')
  });
  const file = upload.json().file;

  for (const invalidRange of ['bytes=999-1000', 'bytes=-0', 'bytes=5-2', 'bytes=0-1, 2-3', 'items=0-2']) {
    const res = await request(instance, file.downloadUrl, { headers: { Range: invalidRange } });
    assert.equal(res.status, 416, `Expected 416 for ${invalidRange}`);
    assert.equal(res.headers['content-range'], 'bytes */10');
  }

  assert.equal((await request(instance, `/s/${instance.token}/`, { method: 'POST' })).status, 405);
  assert.equal((await request(instance, `/s/${instance.token}/api/files`, { method: 'POST' })).status, 405);
  assert.equal((await request(instance, `/s/${instance.token}/api/texts`, { method: 'DELETE' })).status, 405);
  assert.equal((await request(instance, file.downloadUrl, { method: 'POST' })).status, 405);
  assert.equal((await request(instance, '/share.css', { method: 'POST' })).status, 405);
});

test('rejects invalid tokens, non-loopback management clients, bad origins, and unsafe filenames', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const invalidShare = await request(instance, '/s/not-the-right-token/api/files');
  assert.equal(invalidShare.status, 404);

  const badOrigin = await request(instance, '/api/files', { headers: { Origin: 'https://example.com' } });
  assert.equal(badOrigin.status, 403);

  const handler = createRequestHandler(instance.storage, { version: '1.0.0', port: instance.port });
  const lanClient = await invokeHandlerDirectly(handler, {
    method: 'GET',
    url: '/api/info',
    remoteAddress: '192.168.1.42'
  });
  assert.equal(lanClient.status, 403);
  assert.match(lanClient.json().error, /only on this computer/i);

  const upload = await request(instance, '/api/files?name=..%2F..%2Fescape.txt', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN },
    body: 'safe'
  });
  assert.equal(upload.status, 201);
  assert.equal(upload.json().file.name, '..-..-escape.txt');
  assert.equal(fs.existsSync(path.join(instance.dataDir, 'escape.txt')), false);

  const traversal = await request(instance, '/s/%2e%2e%2fetc/passwd');
  assert.equal(traversal.status, 404);
});

test('deletes metadata and file contents together and supports bulk clear', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const first = (await request(instance, '/api/files?name=one.txt', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN },
    body: 'remove me'
  })).json().file;

  const deleted = await request(instance, `/api/files/${first.id}`, {
    method: 'DELETE',
    headers: { Origin: EXT_ORIGIN }
  });
  assert.equal(deleted.status, 200);
  assert.equal((await request(instance, first.downloadUrl)).status, 404);

  await request(instance, '/api/files?name=a.txt', { method: 'POST', headers: { Origin: EXT_ORIGIN }, body: 'a' });
  await request(instance, '/api/files?name=b.txt', { method: 'POST', headers: { Origin: EXT_ORIGIN }, body: 'b' });

  const forbiddenClear = await request(instance, '/api/files', {
    method: 'DELETE',
    headers: { Origin: 'https://evil.example' }
  });
  assert.equal(forbiddenClear.status, 403);

  const cleared = await request(instance, '/api/files', {
    method: 'DELETE',
    headers: { Origin: EXT_ORIGIN }
  });
  assert.equal(cleared.status, 200);
  assert.equal(cleared.json().removed, 2);

  const list = await request(instance, '/api/files', { headers: { Origin: EXT_ORIGIN } });
  assert.equal(list.json().files.length, 0);
});

test('recovers cleanly from stale temp files, corrupt metadata, and orphaned files', async (t) => {
  const dataDir = await fsp.mkdtemp(path.join(os.tmpdir(), 'lan-transfer-corrupt-'));
  t.after(() => fsp.rm(dataDir, { recursive: true, force: true }));

  await fsp.mkdir(path.join(dataDir, 'files'), { recursive: true });
  await fsp.mkdir(path.join(dataDir, 'metadata'), { recursive: true });
  await fsp.mkdir(path.join(dataDir, 'texts'), { recursive: true });

  await fsp.writeFile(path.join(dataDir, 'files', 'stale.tmp'), 'partial');
  await fsp.writeFile(path.join(dataDir, 'metadata', 'stale.json.tmp'), '{');
  await fsp.writeFile(path.join(dataDir, 'texts', 'stale.json.tmp'), '{');

  const orphanId = 'aaaaaaaaaaaaaaaaaaaaaaaa';
  const corruptId = 'bbbbbbbbbbbbbbbbbbbbbbbb';
  await fsp.writeFile(path.join(dataDir, 'files', `${orphanId}.bin`), 'orphan');
  await fsp.writeFile(path.join(dataDir, 'files', `${corruptId}.bin`), 'corrupt-body');
  await fsp.writeFile(path.join(dataDir, 'metadata', `${corruptId}.json`), '{broken json');

  const storage = await createStorage(dataDir);
  assert.equal(fs.existsSync(path.join(dataDir, 'files', 'stale.tmp')), false);
  assert.equal(fs.existsSync(path.join(dataDir, 'metadata', 'stale.json.tmp')), false);
  assert.equal(fs.existsSync(path.join(dataDir, 'texts', 'stale.json.tmp')), false);

  assert.deepEqual(await storage.listRecords(), []);
  assert.equal(await storage.removeRecord(orphanId), true);
  assert.equal(await storage.removeRecord(corruptId), true);
  assert.equal(fs.existsSync(path.join(dataDir, 'files', `${orphanId}.bin`)), false);
  assert.equal(fs.existsSync(path.join(dataDir, 'files', `${corruptId}.bin`)), false);
  assert.equal(fs.existsSync(path.join(dataDir, 'metadata', `${corruptId}.json`)), false);
});

test('shares text through the desktop API and the phone listing', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());
  const text = '会议纪要：明天 10:00 讨论上线计划。\n链接 https://example.com/a?b=1';

  const created = await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text })
  });
  assert.equal(created.status, 201);
  const textItem = created.json().textItem;
  assert.equal(textItem.text, text);
  assert.match(textItem.id, /^[a-f0-9]{24}$/);
  assert.ok(Number.isFinite(Date.parse(textItem.createdAt)));

  const info = await request(instance, '/api/info', { headers: { Origin: EXT_ORIGIN } });
  assert.equal(info.status, 200);
  assert.equal(info.json().texts.length, 1);
  assert.equal(info.json().texts[0].id, textItem.id);
  assert.equal(info.json().maxTextLength, 20000);
  assert.equal(info.json().maxTextItems, 20);

  const phoneList = await request(instance, `/s/${instance.token}/api/texts`);
  assert.equal(phoneList.status, 200);
  assert.equal(phoneList.json().texts[0].text, text);

  const phonePage = await request(instance, `/s/${instance.token}/`);
  assert.match(phonePage.body.toString(), /Shared text/);
  assert.doesNotMatch(phonePage.body.toString(), /id="loadingList"/);
});

test('validates text size, rejects empty or malformed text, deletes and clears text', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const empty = await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: '   ' })
  });
  assert.equal(empty.status, 400);

  const tooLong = await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: 'a'.repeat(20001) })
  });
  assert.equal(tooLong.status, 413);

  const malformed = await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: '{not json'
  });
  assert.equal(malformed.status, 400);

  const created = await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: '删除我' })
  });
  const id = created.json().textItem.id;

  const loopbackDelete = await request(instance, `/api/texts/${id}`, { method: 'DELETE' });
  assert.equal(loopbackDelete.status, 200);

  const listing = await request(instance, `/s/${instance.token}/api/texts`);
  assert.equal(listing.json().texts.length, 0);

  await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: 'batch-1' })
  });
  await request(instance, '/api/texts', {
    method: 'POST',
    headers: { Origin: EXT_ORIGIN, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: 'batch-2' })
  });

  const cleared = await request(instance, '/api/texts', {
    method: 'DELETE',
    headers: { Origin: EXT_ORIGIN }
  });
  assert.equal(cleared.status, 200);
  assert.equal(cleared.json().removed, 2);
  assert.equal((await request(instance, `/s/${instance.token}/api/texts`)).json().texts.length, 0);

  const hiddenTexts = await request(instance, '/s/wrong-token/api/texts');
  assert.equal(hiddenTexts.status, 404);
});

test('keeps only the most recent 20 text items deterministically under rapid bursts and reads legacy .txt', async (t) => {
  const instance = await makeTestServer();
  t.after(() => instance.cleanup());

  const legacyId = '00000001aaaaaaaaaaaaaaaa';
  await fsp.writeFile(path.join(instance.storage.textsDir, `${legacyId}.txt`), 'legacy-note', { mode: 0o600 });
  assert.equal((await instance.storage.listTextRecords())[0].text, 'legacy-note');
  assert.equal(await instance.storage.removeTextRecord(legacyId), true);

  const submissions = [];
  for (let index = 0; index < 25; index += 1) {
    submissions.push(instance.storage.addText(`item-${index}`));
  }
  await Promise.all(submissions);

  const listing = await request(instance, `/s/${instance.token}/api/texts`);
  const texts = listing.json().texts;
  assert.equal(texts.length, 20);
  assert.equal(texts[0].text, 'item-24');
  assert.equal(texts[19].text, 'item-5');
});

test('unit helpers rank LAN addresses, validate loopback/ranges, and normalize filenames', () => {
  assert.equal(normalizeFileName(''), 'untitled-file');
  assert.equal(normalizeFileName('dir/sub\\file\u0000.txt'), 'dir-sub-file.txt');

  assert.equal(isLoopback('127.0.0.1'), true);
  assert.equal(isLoopback('::1'), true);
  assert.equal(isLoopback('::ffff:127.0.0.1'), true);
  assert.equal(isLoopback('192.168.1.5'), false);

  assert.equal(isPrivateIpv4('10.0.0.2'), true);
  assert.equal(isPrivateIpv4('172.16.4.1'), true);
  assert.equal(isPrivateIpv4('192.168.0.10'), true);
  assert.equal(isPrivateIpv4('8.8.8.8'), false);
  assert.equal(isPrivateIpv4('172.32.0.1'), false);

  const ranked = getLanAddresses(34567, {
    utun3: [{ family: 'IPv4', internal: false, address: '10.8.0.2' }],
    lo0: [{ family: 'IPv4', internal: true, address: '127.0.0.1' }],
    en2: [{ family: 'IPv4', internal: false, address: '192.168.1.90' }],
    en0: [
      { family: 'IPv6', internal: false, address: 'fe80::1' },
      { family: 'IPv4', internal: false, address: '192.168.1.12' },
      { family: 'IPv4', internal: false, address: '1.1.1.1' }
    ]
  });
  assert.deepEqual(ranked.map((item) => item.interface), ['en0', 'en2', 'utun3']);
  assert.equal(ranked[0].url, 'http://192.168.1.12:34567/');

  assert.deepEqual(parseByteRange('bytes=0-3', 10), { ok: true, start: 0, end: 3 });
  assert.deepEqual(parseByteRange('bytes=-4', 10), { ok: true, start: 6, end: 9 });
  assert.deepEqual(parseByteRange('bytes=8-', 10), { ok: true, start: 8, end: 9 });
  assert.deepEqual(parseByteRange('bytes=0-0', 0), { ok: false });
  assert.deepEqual(parseByteRange('bytes=10-12', 10), { ok: false });
});
