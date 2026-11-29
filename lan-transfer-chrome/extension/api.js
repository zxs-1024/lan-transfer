'use strict';

const API_BASE = 'http://127.0.0.1:34567';
const MAX_CONCURRENT_UPLOADS = 2;

function absoluteShareUrl(relativeUrl) {
  try {
    return new URL(relativeUrl, API_BASE).href;
  } catch {
    return relativeUrl || '';
  }
}

async function parseApiResponse(response, t) {
  let payload = {};
  try {
    payload = await response.json();
  } catch {
    payload = {};
  }
  if (!response.ok) {
    throw new Error(payload.error || t('requestFailed', { status: response.status }));
  }
  return payload;
}

async function apiRequest(path, options, t) {
  let response;
  try {
    response = await fetch(`${API_BASE}${path}`, options);
  } catch {
    const error = new Error(t('helperUnavailable'));
    error.code = 'OFFLINE';
    throw error;
  }
  const payload = await parseApiResponse(response, t);
  if (response.status === 204) return null;
  return payload;
}

function uploadFileXhr(file, { onProgress, t }) {
  return new Promise((resolve, reject) => {
    const request = new XMLHttpRequest();
    const params = new URLSearchParams({ name: file.name });
    request.open('POST', `${API_BASE}/api/files?${params.toString()}`);
    request.setRequestHeader('Content-Type', file.type || 'application/octet-stream');
    request.setRequestHeader('X-File-Type', file.type || 'application/octet-stream');

    request.upload.addEventListener('progress', (event) => {
      if (typeof onProgress !== 'function') return;
      const loaded = event.lengthComputable ? event.loaded : Math.min(event.loaded || 0, file.size || 0);
      const total = event.lengthComputable ? event.total : (file.size || 0);
      onProgress(loaded, total);
    });

    request.addEventListener('load', () => {
      let payload = {};
      try {
        payload = JSON.parse(request.responseText || '{}');
      } catch {
        payload = {};
      }
      if (request.status >= 200 && request.status < 300) {
        if (typeof onProgress === 'function') onProgress(file.size || 1, file.size || 1);
        resolve(payload.file);
      } else {
        reject(new Error(payload.error || t('uploadFailed', { status: request.status })));
      }
    });

    request.addEventListener('error', () => reject(new Error(t('uploadDisconnected'))));
    request.addEventListener('abort', () => reject(new Error(t('uploadCancelled'))));
    request.send(file);
  });
}

async function triggerBrowserDownload(file, t) {
  const url = absoluteShareUrl(file.downloadUrl);
  if (typeof chrome !== 'undefined' && chrome.downloads && typeof chrome.downloads.download === 'function') {
    const downloadId = await chrome.downloads.download({
      url,
      filename: file.name,
      conflictAction: 'uniquify',
      saveAs: false
    });
    if (!downloadId) throw new Error(t('downloadNotStarted'));
    return;
  }

  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = file.name;
  anchor.rel = 'noopener';
  document.body.append(anchor);
  anchor.click();
  anchor.remove();
}

function openExternalUrl(url) {
  if (typeof chrome !== 'undefined' && chrome.tabs && typeof chrome.tabs.create === 'function') {
    chrome.tabs.create({ url });
    return;
  }
  window.open(url, '_blank', 'noopener,noreferrer');
}
