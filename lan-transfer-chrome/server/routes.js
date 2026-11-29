'use strict';

const fs = require('node:fs');
const fsp = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { pipeline } = require('node:stream/promises');
const {
  PUBLIC_DIR,
  MAX_TEXT_LENGTH,
  MAX_TEXT_ITEMS,
  normalizeFileName,
  extensionMimeType
} = require('./config');
const { isLoopback, getLanAddresses } = require('./network');
const {
  setSecurityHeaders,
  setPublicPageHeaders,
  escapeHtml,
  tokensMatch,
  adminCorsHeaders,
  isAllowedAdminOrigin,
  sendJson,
  sendText,
  readRequestBody
} = require('./http');
const { serveStatic, streamDownload } = require('./streaming');

const STATIC_PUBLIC_PATHS = new Set([
  '/share.css',
  '/i18n.js',
  '/shared-ui.js',
  '/apple-touch-icon.png',
  '/vendor/lucide.min.js'
]);

function publicFile(record, token) {
  return {
    id: record.id,
    name: record.name,
    size: record.size,
    mime: record.mime,
    createdAt: record.createdAt,
    downloadUrl: `/s/${token}/download/${record.id}`
  };
}

function publicText(record) {
  const createdAt = typeof record.createdAt === 'string'
    ? record.createdAt
    : new Date(record.createdAt).toISOString();
  return {
    id: record.id,
    text: record.text,
    createdAt
  };
}

function createRequestHandler(storage, instanceInfo) {
  async function handleAdminRequest(req, res, pathname, url, method, origin) {
    if (!isLoopback(req.socket.remoteAddress)) {
      sendJson(res, 403, { error: 'Management API is available only on this computer.' });
      return;
    }
    if (!isAllowedAdminOrigin(origin)) {
      sendJson(res, 403, { error: 'Origin is not allowed.' });
      return;
    }

    const corsHeaders = adminCorsHeaders(origin);
    setSecurityHeaders(res);

    if (method === 'OPTIONS') {
      res.writeHead(204, corsHeaders);
      res.end();
      return;
    }

    if (pathname === '/api/info' && method === 'GET') {
      const [records, texts] = await Promise.all([
        storage.listRecords(),
        storage.listTextRecords()
      ]);
      const lanAddresses = getLanAddresses(instanceInfo.port);
      const shareUrls = lanAddresses.map((entry) => ({
        ...entry,
        url: `${entry.url}s/${storage.token}/`
      }));
      sendJson(res, 200, {
        name: 'LAN Transfer',
        version: instanceInfo.version,
        hostname: os.hostname(),
        port: instanceInfo.port,
        lanAvailable: shareUrls.length > 0,
        addresses: shareUrls,
        shareUrl: shareUrls[0]?.url || `http://127.0.0.1:${instanceInfo.port}/s/${storage.token}/`,
        files: records.map((record) => publicFile(record, storage.token)),
        texts: texts.map(publicText),
        maxTextLength: MAX_TEXT_LENGTH,
        maxTextItems: MAX_TEXT_ITEMS
      }, corsHeaders);
      return;
    }

    if (pathname === '/api/texts' && method === 'GET') {
      const texts = await storage.listTextRecords();
      sendJson(res, 200, {
        texts: texts.map(publicText),
        maxTextLength: MAX_TEXT_LENGTH,
        maxTextItems: MAX_TEXT_ITEMS
      }, corsHeaders);
      return;
    }

    if (pathname === '/api/texts' && method === 'POST') {
      let body;
      try {
        body = JSON.parse(await readRequestBody(req));
      } catch (error) {
        if (error.code === 'PAYLOAD_TOO_LARGE') {
          sendJson(res, 413, { error: `Text cannot exceed ${MAX_TEXT_LENGTH} characters.` }, corsHeaders);
          return;
        }
        if (error instanceof SyntaxError) {
          sendJson(res, 400, { error: 'Invalid JSON request body.' }, corsHeaders);
          return;
        }
        throw error;
      }

      const text = typeof body?.text === 'string' ? body.text : '';
      if (!text.trim()) {
        sendJson(res, 400, { error: 'Text cannot be empty.' }, corsHeaders);
        return;
      }
      if (text.length > MAX_TEXT_LENGTH) {
        sendJson(res, 413, { error: `Text cannot exceed ${MAX_TEXT_LENGTH} characters.` }, corsHeaders);
        return;
      }

      const record = await storage.addText(text);
      sendJson(res, 201, { textItem: publicText(record) }, corsHeaders);
      return;
    }

    if (pathname === '/api/texts' && method === 'DELETE') {
      const removed = await storage.clearTextRecords();
      sendJson(res, 200, { ok: true, removed }, corsHeaders);
      return;
    }

    const deleteTextMatch = /^\/api\/texts\/([a-f0-9]{24})$/.exec(pathname);
    if (deleteTextMatch && method === 'DELETE') {
      const removed = await storage.removeTextRecord(deleteTextMatch[1]);
      sendJson(res, removed ? 200 : 404, removed ? { ok: true } : { error: 'Text not found.' }, corsHeaders);
      return;
    }

    if (pathname === '/api/files' && method === 'GET') {
      const records = await storage.listRecords();
      sendJson(res, 200, { files: records.map((record) => publicFile(record, storage.token)) }, corsHeaders);
      return;
    }

    if (pathname === '/api/files' && method === 'POST') {
      const name = normalizeFileName(url.searchParams.get('name'));
      const requestedMime = String(req.headers['x-file-type'] || '').slice(0, 120);
      const mime = /^[\w.+-]+\/[\w.+-]+$/.test(requestedMime) ? requestedMime : extensionMimeType(name);
      const tempId = crypto.randomBytes(12).toString('hex');
      const tempPath = path.join(storage.filesDir, `${tempId}.tmp`);

      try {
        await pipeline(req, fs.createWriteStream(tempPath, { flags: 'wx', mode: 0o600 }));
        const stats = await fsp.stat(tempPath);
        const record = await storage.addRecord({ name, mime, tempPath, size: stats.size });
        sendJson(res, 201, { file: publicFile(record, storage.token) }, corsHeaders);
      } catch (error) {
        await fsp.rm(tempPath, { force: true });
        if (req.destroyed) return;
        throw error;
      }
      return;
    }

    if (pathname === '/api/files' && method === 'DELETE') {
      const removed = await storage.clearRecords();
      sendJson(res, 200, { ok: true, removed }, corsHeaders);
      return;
    }

    const deleteFileMatch = /^\/api\/files\/([a-f0-9]{24})$/.exec(pathname);
    if (deleteFileMatch && method === 'DELETE') {
      const removed = await storage.removeRecord(deleteFileMatch[1]);
      sendJson(res, removed ? 200 : 404, removed ? { ok: true } : { error: 'File not found.' }, corsHeaders);
      return;
    }

    sendJson(res, 404, { error: 'Not found.' }, corsHeaders);
  }

  return async function handleRequest(req, res) {
    const method = req.method || 'GET';
    const url = new URL(req.url || '/', 'http://localhost');
    const pathname = url.pathname;
    const origin = req.headers.origin;

    if (STATIC_PUBLIC_PATHS.has(pathname)) {
      if (method !== 'GET' && method !== 'HEAD') {
        sendText(res, 405, 'Method not allowed');
        return;
      }
      await serveStatic(res, pathname.slice(1), method);
      return;
    }

    if (pathname.startsWith('/api/')) {
      await handleAdminRequest(req, res, pathname, url, method, origin);
      return;
    }

    const sharePageMatch = /^\/s\/([A-Za-z0-9_-]+)\/?$/.exec(pathname);
    if (sharePageMatch) {
      if (!tokensMatch(sharePageMatch[1], storage.token)) {
        sendText(res, 404, 'Share link not found');
        return;
      }
      if (method !== 'GET' && method !== 'HEAD') {
        sendText(res, 405, 'Method not allowed');
        return;
      }
      const html = (await fsp.readFile(path.join(PUBLIC_DIR, 'share.html'), 'utf8'))
        .replaceAll('__SHARE_TOKEN__', escapeHtml(sharePageMatch[1]))
        .replaceAll('__HOSTNAME__', escapeHtml(os.hostname()));
      setPublicPageHeaders(res);
      res.setHeader('Content-Type', 'text/html; charset=utf-8');
      res.setHeader('Content-Length', Buffer.byteLength(html));
      res.writeHead(200);
      res.end(method === 'HEAD' ? undefined : html);
      return;
    }

    const tokenizedScriptMatch = /^\/s\/([A-Za-z0-9_-]+)\/(share|i18n|shared-ui)\.js$/.exec(pathname);
    if (tokenizedScriptMatch) {
      if (!tokensMatch(tokenizedScriptMatch[1], storage.token)) {
        sendText(res, 404, 'Share link not found');
        return;
      }
      if (method !== 'GET' && method !== 'HEAD') {
        sendText(res, 405, 'Method not allowed');
        return;
      }
      const script = (await fsp.readFile(path.join(PUBLIC_DIR, `${tokenizedScriptMatch[2]}.js`), 'utf8'))
        .replaceAll('__SHARE_TOKEN__', JSON.stringify(tokenizedScriptMatch[1]).slice(1, -1));
      setPublicPageHeaders(res);
      res.setHeader('Content-Type', 'text/javascript; charset=utf-8');
      res.setHeader('Content-Length', Buffer.byteLength(script));
      res.writeHead(200);
      res.end(method === 'HEAD' ? undefined : script);
      return;
    }

    const publicApiMatch = /^\/s\/([A-Za-z0-9_-]+)\/api\/(files|texts)\/?$/.exec(pathname);
    if (publicApiMatch) {
      if (!tokensMatch(publicApiMatch[1], storage.token)) {
        sendJson(res, 404, { error: 'Share link not found.' });
        return;
      }
      if (method !== 'GET') {
        sendJson(res, 405, { error: 'Method not allowed.' });
        return;
      }
      setSecurityHeaders(res);
      if (publicApiMatch[2] === 'texts') {
        const texts = await storage.listTextRecords();
        sendJson(res, 200, {
          hostname: os.hostname(),
          texts: texts.map(publicText)
        });
        return;
      }
      const records = await storage.listRecords();
      sendJson(res, 200, {
        hostname: os.hostname(),
        files: records.map((record) => publicFile(record, storage.token))
      });
      return;
    }

    const downloadMatch = /^\/s\/([A-Za-z0-9_-]+)\/download\/([a-f0-9]{24})\/?$/.exec(pathname);
    if (downloadMatch) {
      if (!tokensMatch(downloadMatch[1], storage.token)) {
        sendText(res, 404, 'File not found');
        return;
      }
      if (method !== 'GET' && method !== 'HEAD') {
        sendText(res, 405, 'Method not allowed');
        return;
      }
      const inline = url.searchParams.get('inline') === '1';
      await streamDownload(req, res, storage, downloadMatch[2], { inline });
      return;
    }

    if (pathname === '/' && method === 'GET') {
      setSecurityHeaders(res);
      sendText(res, 200, 'LAN Transfer local helper is running.');
      return;
    }

    setSecurityHeaders(res);
    sendText(res, 404, 'Not found');
  };
}

module.exports = {
  createRequestHandler,
  publicFile,
  publicText
};
