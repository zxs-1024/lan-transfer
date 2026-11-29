'use strict';

const AUTO_ADD_STORAGE_KEY = 'lan-transfer-auto-add-text';
const SELECTED_ADDRESS_STORAGE_KEY = 'lan-transfer-selected-address';
const ACTIVE_TAB_STORAGE_KEY = 'lan-transfer-active-tab';
const translator = createTranslator(localStorage.getItem(LANGUAGE_STORAGE_KEY));
const t = (key, values) => translator.t(key, values);

const elements = {
  app: document.querySelector('#app'),
  languageSwitch: document.querySelector('#languageSwitch'),
  refreshButton: document.querySelector('#refreshButton'),
  statusPill: document.querySelector('#statusPill'),
  statusPillText: document.querySelector('#statusPillText'),
  offlineView: document.querySelector('#offlineView'),
  offlineTitle: document.querySelector('#offlineTitle'),
  offlineDetail: document.querySelector('#offlineDetail'),
  startCommandText: document.querySelector('#startCommandText'),
  copyCommandButton: document.querySelector('#copyCommandButton'),
  copyCommandIcon: document.querySelector('#copyCommandIcon'),
  copyCommandLabel: document.querySelector('#copyCommandLabel'),
  retryButton: document.querySelector('#retryButton'),
  connectedWorkspace: document.querySelector('#connectedWorkspace'),
  localOnlyBanner: document.querySelector('#localOnlyBanner'),
  noticeTitle: document.querySelector('#noticeTitle'),
  noticeDetail: document.querySelector('#noticeDetail'),
  qrThumbButton: document.querySelector('#qrThumbButton'),
  qrThumbCanvas: document.querySelector('#qrThumbCanvas'),
  qrPlaceholder: document.querySelector('#qrPlaceholder'),
  qrPlaceholderText: document.querySelector('#qrPlaceholderText'),
  qrExpandBadge: document.querySelector('#qrExpandBadge'),
  shareActions: document.querySelector('#shareActions'),
  shareUrl: document.querySelector('#shareUrl'),
  copyButton: document.querySelector('#copyButton'),
  copyButtonIcon: document.querySelector('#copyButtonIcon'),
  copyButtonLabel: document.querySelector('#copyButtonLabel'),
  openButton: document.querySelector('#openButton'),
  addresses: document.querySelector('#addresses'),
  workspaceTabs: document.querySelector('#workspaceTabs'),
  tabFilesButton: document.querySelector('#tabFilesButton'),
  tabTextButton: document.querySelector('#tabTextButton'),
  tabFilesCount: document.querySelector('#tabFilesCount'),
  tabTextCount: document.querySelector('#tabTextCount'),
  filesPane: document.querySelector('#filesPane'),
  textPane: document.querySelector('#textPane'),
  dropBarTrigger: document.querySelector('#dropBarTrigger'),
  clearFilesControl: document.querySelector('#clearFilesControl'),
  addButton: document.querySelector('#addButton'),
  fileInput: document.querySelector('#fileInput'),
  uploadState: document.querySelector('#uploadState'),
  uploadName: document.querySelector('#uploadName'),
  uploadProgress: document.querySelector('#uploadProgress'),
  progressBar: document.querySelector('#progressBar'),
  fileList: document.querySelector('#fileList'),
  emptyState: document.querySelector('#emptyState'),
  emptyTitle: document.querySelector('#emptyTitle'),
  emptyHint: document.querySelector('#emptyHint'),
  clearTextsControl: document.querySelector('#clearTextsControl'),
  autoAddToggle: document.querySelector('#autoAddToggle'),
  textInput: document.querySelector('#textInput'),
  textLimit: document.querySelector('#textLimit'),
  shortcutHint: document.querySelector('#shortcutHint'),
  charCounter: document.querySelector('#charCounter'),
  pasteTextButton: document.querySelector('#pasteTextButton'),
  addTextButton: document.querySelector('#addTextButton'),
  textList: document.querySelector('#textList'),
  textEmpty: document.querySelector('#textEmpty'),
  qrLightbox: document.querySelector('#qrLightbox'),
  closeQrLightbox: document.querySelector('#closeQrLightbox'),
  qrLightboxCanvas: document.querySelector('#qrLightboxCanvas'),
  qrLightboxUrl: document.querySelector('#qrLightboxUrl'),
  qrLightboxAddresses: document.querySelector('#qrLightboxAddresses'),
  lightboxCopyButton: document.querySelector('#lightboxCopyButton'),
  lightboxCopyIcon: document.querySelector('#lightboxCopyIcon'),
  lightboxCopyLabel: document.querySelector('#lightboxCopyLabel'),
  lightboxOpenButton: document.querySelector('#lightboxOpenButton'),
  dropOverlay: document.querySelector('#dropOverlay'),
  toast: document.querySelector('#toast')
};

const savedTab = localStorage.getItem(ACTIVE_TAB_STORAGE_KEY);

const state = {
  info: null,
  connectionStatus: 'connecting',
  errorIsOffline: false,
  errorDetail: '',
  refreshing: false,
  uploading: false,
  addingText: false,
  clearingFiles: false,
  clearingTexts: false,
  activeTab: savedTab === 'text' ? 'text' : 'files',
  qrLightboxOpen: false,
  visibleFiles: [],
  visibleTexts: [],
  maxTextLength: 20000,
  maxTextItems: 20,
  autoAddText: localStorage.getItem(AUTO_ADD_STORAGE_KEY) !== 'false',
  selectedAddressUrl: localStorage.getItem(SELECTED_ADDRESS_STORAGE_KEY) || '',
  expandedTextIds: new Set(),
  pendingDelete: null,
  pendingClear: null,
  busyIds: new Set(),
  copiedKeys: new Set(),
  copiedTimers: new Map(),
  uploadProgress: {
    totalFiles: 0,
    completedFiles: 0,
    currentFileName: '',
    percent: 0
  },
  dragCounter: 0,
  toastTimer: null
};

function showToast(message, kind = 'success') {
  clearTimeout(state.toastTimer);
  elements.toast.textContent = message;
  elements.toast.classList.toggle('error', kind === 'error');
  elements.toast.hidden = false;
  state.toastTimer = setTimeout(() => {
    elements.toast.hidden = true;
  }, 2600);
}

function flashCopied(key) {
  clearTimeout(state.copiedTimers.get(key));
  state.copiedKeys.add(key);
  renderAll();
  const timer = setTimeout(() => {
    state.copiedKeys.delete(key);
    state.copiedTimers.delete(key);
    renderAll();
  }, 1600);
  state.copiedTimers.set(key, timer);
}

function clearPendingConfirmations() {
  state.pendingDelete = null;
  state.pendingClear = null;
}

function setActiveTab(tab) {
  const nextTab = tab === 'text' ? 'text' : 'files';
  state.activeTab = nextTab;
  localStorage.setItem(ACTIVE_TAB_STORAGE_KEY, nextTab);
  clearPendingConfirmations();
  renderAll();
}

const renderCallbacks = {
  onError: (message) => showToast(message, 'error'),
  onSelectAddress(url) {
    state.selectedAddressUrl = url;
    localStorage.setItem(SELECTED_ADDRESS_STORAGE_KEY, url);
    renderStatus(elements, state, t);
    renderConnectDock(elements, state, t, renderCallbacks);
  },
  onRequestClear(kind) {
    state.pendingDelete = null;
    state.pendingClear = kind;
    renderAll();
  },
  onRequestDelete(kind, id) {
    state.pendingClear = null;
    state.pendingDelete = { kind, id };
    renderAll();
  },
  onCancelConfirm() {
    clearPendingConfirmations();
    renderAll();
  },
  onToggleExpandText(id) {
    if (state.expandedTextIds.has(id)) state.expandedTextIds.delete(id);
    else state.expandedTextIds.add(id);
    renderTexts(elements, state, translator, renderCallbacks);
  },
  onCopyText: (textItem) => copyTextFromComputer(textItem),
  onOpenUrl: (href) => openExternalUrl(href),
  onConfirmDeleteText: (textItem) => deleteText(textItem),
  onConfirmClearTexts: () => clearAllTexts(),
  onDownloadFile: (file) => downloadFile(file),
  onConfirmDeleteFile: (file) => deleteFile(file),
  onConfirmClearFiles: () => clearAllFiles()
};

function renderAll() {
  renderStatus(elements, state, t);
  renderConnectDock(elements, state, t, renderCallbacks);
  renderTabs(elements, state);
  renderTexts(elements, state, translator, renderCallbacks);
  renderFiles(elements, state, translator, renderCallbacks);
}

async function connect({ quiet = false } = {}) {
  state.refreshing = true;
  if (!quiet) {
    state.connectionStatus = 'connecting';
    state.errorIsOffline = false;
    state.errorDetail = '';
  }
  renderStatus(elements, state, t);

  try {
    const info = await apiRequest('/api/info', undefined, t);
    state.info = info;
    state.visibleFiles = Array.isArray(info.files) ? info.files : [];
    state.visibleTexts = Array.isArray(info.texts) ? info.texts : [];
    state.maxTextLength = Number(info.maxTextLength) || state.maxTextLength;
    state.maxTextItems = Number(info.maxTextItems) || state.maxTextItems;
    elements.textInput.maxLength = state.maxTextLength;

    if (state.selectedAddressUrl && !(info.addresses || []).some((entry) => entry.url === state.selectedAddressUrl)) {
      state.selectedAddressUrl = info.addresses?.[0]?.url || '';
    }

    state.connectionStatus = info.lanAvailable ? 'connected' : 'local-only';
    state.errorIsOffline = false;
    state.errorDetail = '';
  } catch (error) {
    state.info = null;
    state.visibleFiles = [];
    state.visibleTexts = [];
    state.qrLightboxOpen = false;
    clearPendingConfirmations();
    state.connectionStatus = 'error';
    state.errorIsOffline = error.code === 'OFFLINE';
    state.errorDetail = error.message;
  } finally {
    state.refreshing = false;
    renderAll();
  }
}

async function addText(rawText) {
  const text = String(rawText || '');
  if (!text.trim() || state.addingText) return;
  if (!state.info) {
    showToast(t('startHelperFirst'), 'error');
    return;
  }
  if (text.length > state.maxTextLength) {
    showToast(t('textTooLong', { count: state.maxTextLength.toLocaleString() }), 'error');
    return;
  }

  state.addingText = true;
  renderTexts(elements, state, translator, renderCallbacks);
  try {
    const payload = await apiRequest('/api/texts', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text })
    }, t);
    state.visibleTexts = [payload.textItem, ...state.visibleTexts].slice(0, state.maxTextItems);
    elements.textInput.value = '';
    clearPendingConfirmations();
    showToast(t('textAdded'));
  } catch (error) {
    if (error.code === 'OFFLINE') await connect({ quiet: true });
    showToast(error.message, 'error');
  } finally {
    state.addingText = false;
    renderAll();
    elements.textInput.focus();
  }
}

function insertTextAtSelection(textarea, text) {
  const start = textarea.selectionStart ?? textarea.value.length;
  const end = textarea.selectionEnd ?? textarea.value.length;
  const nextValue = `${textarea.value.slice(0, start)}${text}${textarea.value.slice(end)}`;
  textarea.value = nextValue.slice(0, state.maxTextLength);
  const caret = Math.min(start + text.length, textarea.value.length);
  textarea.setSelectionRange(caret, caret);
  renderCharCounter(elements, state, t);
}

async function pasteFromClipboardButton() {
  if (!state.info) {
    showToast(t('startHelperFirst'), 'error');
    return;
  }
  try {
    const text = await navigator.clipboard.readText();
    if (!text || !text.trim()) {
      showToast(t('clipboardEmpty'), 'error');
      elements.textInput.focus();
      return;
    }
    if (state.autoAddText) {
      await addText(text);
    } else {
      insertTextAtSelection(elements.textInput, text);
      elements.textInput.focus();
    }
  } catch {
    showToast(t('clipboardUnavailable'), 'error');
    elements.textInput.focus();
  }
}

async function copyTextFromComputer(textItem) {
  try {
    await copyToClipboard(textItem.text);
    flashCopied(`text:${textItem.id}`);
    showToast(t('textCopied'));
  } catch {
    showToast(t('clipboardUnavailable'), 'error');
  }
}

async function copyStartCommand() {
  try {
    await copyToClipboard(elements.startCommandText.textContent || 'npm start');
    flashCopied('start-command');
    showToast(t('commandCopied'));
  } catch {
    showToast(t('clipboardUnavailable'), 'error');
  }
}

async function deleteText(textItem) {
  state.busyIds.add(textItem.id);
  renderTexts(elements, state, translator, renderCallbacks);
  try {
    await apiRequest(`/api/texts/${textItem.id}`, { method: 'DELETE' }, t);
    state.visibleTexts = state.visibleTexts.filter((item) => item.id !== textItem.id);
    state.expandedTextIds.delete(textItem.id);
    clearPendingConfirmations();
    showToast(t('textDeleted'));
  } catch (error) {
    showToast(error.message, 'error');
  } finally {
    state.busyIds.delete(textItem.id);
    renderAll();
  }
}

async function clearAllTexts() {
  state.clearingTexts = true;
  renderTexts(elements, state, translator, renderCallbacks);
  try {
    await apiRequest('/api/texts', { method: 'DELETE' }, t);
    state.visibleTexts = [];
    state.expandedTextIds.clear();
    clearPendingConfirmations();
    showToast(t('textsCleared'));
  } catch (error) {
    showToast(error.message, 'error');
  } finally {
    state.clearingTexts = false;
    renderAll();
  }
}

async function uploadFiles(fileList) {
  const files = Array.from(fileList || []);
  if (files.length === 0 || state.uploading) return;
  if (!state.info) {
    showToast(t('startHelperFirst'), 'error');
    return;
  }

  if (state.activeTab !== 'files') {
    state.activeTab = 'files';
    localStorage.setItem(ACTIVE_TAB_STORAGE_KEY, 'files');
  }

  const totalBytes = files.reduce((sum, file) => sum + Math.max(file.size || 0, 1), 0);
  const loadedByIndex = new Map();
  let completed = 0;
  let failed = 0;
  let nextIndex = 0;

  state.uploading = true;
  clearPendingConfirmations();
  state.uploadProgress = {
    totalFiles: files.length,
    completedFiles: 0,
    currentFileName: files[0].name,
    percent: 0
  };
  renderAll();

  function updateAggregateProgress(fileIndex, loaded, fileTotal) {
    const weight = Math.max(files[fileIndex].size || 0, 1);
    const ratio = fileTotal > 0 ? Math.min(loaded / fileTotal, 1) : 1;
    loadedByIndex.set(fileIndex, weight * ratio);
    let sumLoaded = 0;
    for (const value of loadedByIndex.values()) sumLoaded += value;
    const nextPercent = Math.min(100, Math.round((sumLoaded / totalBytes) * 100));
    state.uploadProgress.percent = Math.max(state.uploadProgress.percent, nextPercent);
    renderUploadProgress(elements, state, t);
  }

  async function worker() {
    while (nextIndex < files.length) {
      const currentIndex = nextIndex;
      nextIndex += 1;
      const file = files[currentIndex];
      state.uploadProgress.currentFileName = file.name;
      renderUploadProgress(elements, state, t);
      try {
        await uploadFileXhr(file, {
          t,
          onProgress: (loaded, total) => updateAggregateProgress(currentIndex, loaded, total)
        });
        completed += 1;
        state.uploadProgress.completedFiles = completed + failed;
        updateAggregateProgress(currentIndex, file.size || 1, file.size || 1);
      } catch (error) {
        failed += 1;
        state.uploadProgress.completedFiles = completed + failed;
        updateAggregateProgress(currentIndex, file.size || 1, file.size || 1);
        showToast(t('uploadItemError', { name: file.name, message: error.message }), 'error');
      }
    }
  }

  try {
    await Promise.all(
      Array.from({ length: Math.min(MAX_CONCURRENT_UPLOADS, files.length) }, () => worker())
    );
    await connect({ quiet: true });
    if (completed === 1 && failed === 0) {
      showToast(t('fileAddedSingle'));
    } else if (completed > 1 && failed === 0) {
      showToast(t('fileAdded', { count: completed }));
    } else if (completed > 0) {
      showToast(t('filesPartiallyAdded', { count: completed, failed }), 'error');
    }
  } finally {
    state.uploading = false;
    state.uploadProgress = { totalFiles: 0, completedFiles: 0, currentFileName: '', percent: 0 };
    renderAll();
  }
}

async function downloadFile(file) {
  try {
    await triggerBrowserDownload(file, t);
    showToast(t('downloading', { name: file.name }));
  } catch (error) {
    showToast(t('downloadFailed', { message: error.message }), 'error');
  }
}

async function deleteFile(file) {
  state.busyIds.add(file.id);
  renderFiles(elements, state, translator, renderCallbacks);
  try {
    await apiRequest(`/api/files/${file.id}`, { method: 'DELETE' }, t);
    state.visibleFiles = state.visibleFiles.filter((item) => item.id !== file.id);
    clearPendingConfirmations();
    showToast(t('fileDeleted'));
  } catch (error) {
    showToast(error.message, 'error');
  } finally {
    state.busyIds.delete(file.id);
    renderAll();
  }
}

async function clearAllFiles() {
  state.clearingFiles = true;
  renderFiles(elements, state, translator, renderCallbacks);
  try {
    await apiRequest('/api/files', { method: 'DELETE' }, t);
    state.visibleFiles = [];
    clearPendingConfirmations();
    showToast(t('filesCleared'));
  } catch (error) {
    showToast(error.message, 'error');
  } finally {
    state.clearingFiles = false;
    renderAll();
  }
}

async function copyShareLink() {
  const url = getActiveShareUrl(state);
  if (!state.info || !url) return;
  try {
    await copyToClipboard(url);
    flashCopied('share-link');
    showToast(t('shareLinkCopied'));
  } catch {
    showToast(t('copyLinkFailed'), 'error');
  }
}

function openSharePage() {
  const url = getActiveShareUrl(state);
  if (!state.info || !url) return;
  openExternalUrl(url);
}

function setQrLightboxOpen(open) {
  state.qrLightboxOpen = Boolean(open) && Boolean(state.info?.lanAvailable);
  renderConnectDock(elements, state, t, renderCallbacks);
  if (state.qrLightboxOpen) elements.closeQrLightbox.focus();
}

function setDragging(active) {
  elements.dropOverlay.hidden = !active;
  elements.dropOverlay.setAttribute('aria-hidden', String(!active));
}

function hasDraggedFiles(event) {
  const types = event.dataTransfer?.types;
  if (!types) return false;
  return Array.from(types).includes('Files');
}

function applyLanguage(language, { persist = true } = {}) {
  translator.setLanguage(language);
  if (persist) localStorage.setItem(LANGUAGE_STORAGE_KEY, translator.language);
  applyStaticTranslations(translator);
  document.title = t('brandName');
  elements.autoAddToggle.setAttribute('aria-label', t('autoAdd'));
  elements.fileInput.setAttribute('aria-label', t('selectFiles'));
  renderAll();
}

function openFilePicker() {
  if (!elements.addButton.disabled) elements.fileInput.click();
}

elements.addButton.addEventListener('click', openFilePicker);
elements.dropBarTrigger.addEventListener('click', openFilePicker);
elements.emptyState.addEventListener('click', openFilePicker);
elements.emptyState.addEventListener('keydown', (event) => {
  if (event.key === 'Enter' || event.key === ' ') {
    event.preventDefault();
    openFilePicker();
  }
});

elements.workspaceTabs.addEventListener('click', (event) => {
  const tab = event.target.closest('[data-tab]');
  if (!tab) return;
  setActiveTab(tab.dataset.tab);
});

elements.qrThumbButton.addEventListener('click', () => setQrLightboxOpen(true));
elements.closeQrLightbox.addEventListener('click', () => setQrLightboxOpen(false));
elements.qrLightbox.addEventListener('click', (event) => {
  if (event.target === elements.qrLightbox) setQrLightboxOpen(false);
});
elements.lightboxCopyButton.addEventListener('click', copyShareLink);
elements.lightboxOpenButton.addEventListener('click', openSharePage);

elements.addTextButton.addEventListener('click', () => addText(elements.textInput.value));
elements.pasteTextButton.addEventListener('click', pasteFromClipboardButton);
elements.copyCommandButton.addEventListener('click', copyStartCommand);

elements.autoAddToggle.addEventListener('change', () => {
  state.autoAddText = elements.autoAddToggle.checked;
  localStorage.setItem(AUTO_ADD_STORAGE_KEY, String(state.autoAddText));
  renderTexts(elements, state, translator, renderCallbacks);
  elements.textInput.focus();
});

elements.textInput.addEventListener('input', () => {
  renderCharCounter(elements, state, t);
});

elements.textInput.addEventListener('keydown', (event) => {
  if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) {
    event.preventDefault();
    addText(elements.textInput.value);
  }
});

elements.textInput.addEventListener('paste', (event) => {
  if (!state.autoAddText) return;
  const pasted = event.clipboardData?.getData('text/plain');
  if (!pasted) return;
  event.preventDefault();
  addText(pasted);
});

elements.fileInput.addEventListener('change', () => {
  uploadFiles(elements.fileInput.files);
  elements.fileInput.value = '';
});

elements.retryButton.addEventListener('click', () => connect());
elements.refreshButton.addEventListener('click', () => connect({ quiet: true }));
elements.copyButton.addEventListener('click', copyShareLink);
elements.openButton.addEventListener('click', openSharePage);

elements.languageSwitch.addEventListener('click', (event) => {
  const button = event.target.closest('[data-language]');
  if (!button) return;
  applyLanguage(button.dataset.language);
});

document.addEventListener('keydown', (event) => {
  if (event.key !== 'Escape') return;
  if (state.qrLightboxOpen) {
    setQrLightboxOpen(false);
    return;
  }
  if (state.pendingDelete || state.pendingClear) {
    clearPendingConfirmations();
    renderAll();
  }
});

document.addEventListener('dragenter', (event) => {
  if (!hasDraggedFiles(event)) return;
  event.preventDefault();
  state.dragCounter += 1;
  if (!state.uploading && state.info) setDragging(true);
});

document.addEventListener('dragover', (event) => {
  if (!hasDraggedFiles(event)) return;
  event.preventDefault();
  if (event.dataTransfer) event.dataTransfer.dropEffect = 'copy';
});

document.addEventListener('dragleave', (event) => {
  if (!hasDraggedFiles(event)) return;
  event.preventDefault();
  state.dragCounter = Math.max(0, state.dragCounter - 1);
  if (state.dragCounter === 0) setDragging(false);
});

document.addEventListener('drop', (event) => {
  event.preventDefault();
  state.dragCounter = 0;
  setDragging(false);
  if (event.dataTransfer?.files?.length) uploadFiles(event.dataTransfer.files);
});

window.addEventListener('blur', () => {
  state.dragCounter = 0;
  setDragging(false);
});

hydrateIcons(document);
applyLanguage(translator.language, { persist: false });
connect();
