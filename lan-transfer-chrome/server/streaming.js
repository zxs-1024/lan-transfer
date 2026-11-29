'use strict';

const fs = require('node:fs');
const fsp = require('node:fs/promises');
const path = require('node:path');
const { PUBLIC_DIR, CONTENT_TYPES, SAFE_INLINE_IMAGE_MIMES } = require('./config');
const {
  setSecurityHeaders,
  setPublicPageHeaders,
  safeNameForHeader,
  sendText,
  parseByteRange
} = require('./http');

async function serveStatic(res, fileName, method) {
  const staticPath = path.join(PUBLIC_DIR, fileName);
  let stats;
  try {
    stats = await fsp.stat(staticPath);
  } catch (error) {
    if (error.code === 'ENOENT') {
      sendText(res, 404, 'Not found');
      return;
    }
    throw error;
  }

  const extension = path.extname(staticPath);
  if (fileName === 'share.html') {
    setPublicPageHeaders(res);
  } else {
    setSecurityHeaders(res);
    res.setHeader('Cache-Control', 'public, max-age=3600');
  }
  res.setHeader('Content-Type', CONTENT_TYPES[extension] || 'application/octet-stream');
  res.setHeader('Content-Length', stats.size);
  res.writeHead(200);
  if (method === 'HEAD') {
    res.end();
    return;
  }

  const stream = fs.createReadStream(staticPath);
  stream.on('error', () => {
    if (!res.headersSent) {
      sendText(res, 500, 'Internal server error');
    } else {
      res.destroy();
    }
  });
  stream.pipe(res);
}

async function streamDownload(req, res, storage, id, { inline = false } = {}) {
  const record = await storage.getRecord(id);
  if (!record) {
    sendText(res, 404, 'File not found');
    return;
  }

  const filePath = storage.filePath(id);
  const rangeHeader = req.headers.range;
  const normalizedMime = String(record.mime || '').toLowerCase();
  const useInline = Boolean(inline) && SAFE_INLINE_IMAGE_MIMES.has(normalizedMime);
  const commonHeaders = {
    'Content-Type': record.mime,
    'Content-Disposition': safeNameForHeader(record.name, useInline ? 'inline' : 'attachment'),
    'Accept-Ranges': 'bytes',
    'Cache-Control': 'private, no-store'
  };
  setSecurityHeaders(res);

  if (!rangeHeader) {
    res.writeHead(200, { ...commonHeaders, 'Content-Length': record.size });
    if (req.method === 'HEAD' || record.size === 0) {
      res.end();
      return;
    }
    const stream = fs.createReadStream(filePath);
    stream.on('error', () => res.destroy());
    stream.pipe(res);
    return;
  }

  const range = parseByteRange(rangeHeader, record.size);
  if (!range.ok) {
    res.writeHead(416, { ...commonHeaders, 'Content-Range': `bytes */${record.size}` });
    res.end();
    return;
  }

  res.writeHead(206, {
    ...commonHeaders,
    'Content-Length': range.end - range.start + 1,
    'Content-Range': `bytes ${range.start}-${range.end}/${record.size}`
  });
  if (req.method === 'HEAD') {
    res.end();
    return;
  }

  const stream = fs.createReadStream(filePath, { start: range.start, end: range.end });
  stream.on('error', () => res.destroy());
  stream.pipe(res);
}

module.exports = {
  serveStatic,
  streamDownload
};
