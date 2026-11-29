'use strict';

const path = require('node:path');

const PUBLIC_DIR = path.join(__dirname, 'public');
const DEFAULT_PORT = 34567;
const MAX_NAME_LENGTH = 180;
const MAX_TEXT_LENGTH = 20000;
const MAX_TEXT_ITEMS = 20;
const MAX_JSON_BODY_BYTES = MAX_TEXT_LENGTH * 6 + 4096;
const RECORD_ID_PATTERN = /^[a-f0-9]{24}$/;
const TOKEN_PATTERN = /^[A-Za-z0-9_-]{32,}$/;

const SAFE_INLINE_IMAGE_MIMES = new Set([
  'image/png',
  'image/jpeg',
  'image/gif',
  'image/webp',
  'image/avif'
]);

const CONTENT_TYPES = {
  '.css': 'text/css; charset=utf-8',
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml'
};

const MIME_TYPES = {
  pdf: 'application/pdf',
  png: 'image/png',
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  gif: 'image/gif',
  webp: 'image/webp',
  avif: 'image/avif',
  heic: 'image/heic',
  heif: 'image/heif',
  svg: 'image/svg+xml',
  mp3: 'audio/mpeg',
  wav: 'audio/wav',
  m4a: 'audio/mp4',
  ogg: 'audio/ogg',
  flac: 'audio/flac',
  mp4: 'video/mp4',
  mov: 'video/quicktime',
  webm: 'video/webm',
  mkv: 'video/x-matroska',
  zip: 'application/zip',
  rar: 'application/vnd.rar',
  '7z': 'application/x-7z-compressed',
  tar: 'application/x-tar',
  gz: 'application/gzip',
  txt: 'text/plain; charset=utf-8',
  md: 'text/markdown; charset=utf-8',
  csv: 'text/csv; charset=utf-8',
  json: 'application/json',
  xml: 'application/xml',
  yaml: 'application/yaml',
  yml: 'application/yaml',
  rtf: 'application/rtf',
  doc: 'application/msword',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  xls: 'application/vnd.ms-excel',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ppt: 'application/vnd.ms-powerpoint',
  pptx: 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
};

function normalizeFileName(input) {
  const name = String(input || '')
    .replace(/[\\/]/g, '-')
    .replace(/[\u0000-\u001f\u007f]/g, '')
    .trim()
    .slice(0, MAX_NAME_LENGTH);
  return name || 'untitled-file';
}

function extensionMimeType(name) {
  const extension = path.extname(String(name || '')).slice(1).toLowerCase();
  return MIME_TYPES[extension] || 'application/octet-stream';
}

module.exports = {
  PUBLIC_DIR,
  DEFAULT_PORT,
  MAX_NAME_LENGTH,
  MAX_TEXT_LENGTH,
  MAX_TEXT_ITEMS,
  MAX_JSON_BODY_BYTES,
  RECORD_ID_PATTERN,
  TOKEN_PATTERN,
  SAFE_INLINE_IMAGE_MIMES,
  CONTENT_TYPES,
  MIME_TYPES,
  normalizeFileName,
  extensionMimeType
};
