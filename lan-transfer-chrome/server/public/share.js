'use strict';

const TOKEN = '__SHARE_TOKEN__';
const API_PATH = `/s/${TOKEN}/api/files`;
const TEXT_API_PATH = `/s/${TOKEN}/api/texts`;
const SEARCH_THRESHOLD = 5;
const initialUrlLanguage = getUrlLanguage();
const translator = createTranslator(initialUrlLanguage || localStorage.getItem(LANGUAGE_STORAGE_KEY));
const t = (key, values) => translator.t(key, values);

const elements = {
  brandLink: document.querySelector('#brandLink'),
  refreshButton: document.querySelector('#refreshButton'),
  languageSwitch: document.querySelector('#languageSwitch'),
  batchBar: document.querySelector('#batchBar'),
  copyAllButton: document.querySelector('#copyAllButton'),
  copyAllIcon: document.querySelector('#copyAllIcon'),
  copyAllLabel: document.querySelector('#copyAllLabel'),
  downloadAllButton: document.querySelector('#downloadAllButton'),
  controlsStack: document.querySelector('#controlsStack'),
  filterBar: document.querySelector('#filterBar'),
  filterCountAll: document.querySelector('#filterCountAll'),
  filterCountText: document.querySelector('#filterCountText'),
  filterCountFiles: document.querySelector('#filterCountFiles'),
  searchBar: document.querySelector('#searchBar'),
  searchInput: document.querySelector('#searchInput'),
  clearSearchButton: document.querySelector('#clearSearchButton'),
  loadingMount: document.querySelector('#loadingMount'),
  textPanel: document.querySelector('#textPanel'),
  textList: document.querySelector('#textList'),
  textSummary: document.querySelector('#textSummary'),
  filePanel: document.querySelector('#filePanel'),
  fileList: document.querySelector('#fileList'),
  summary: document.querySelector('#summary'),
  emptySearchState: document.querySelector('#emptySearchState'),
  clearSearchEmptyButton: document.querySelector('#clearSearchEmptyButton'),
  emptyState: document.querySelector('#emptyState'),
  errorState: document.querySelector('#errorState'),
  emptyRefreshButton: document.querySelector('#emptyRefreshButton'),
  errorRefreshButton: document.querySelector('#errorRefreshButton'),
  imageLightbox: document.querySelector('#imageLightbox'),
  lightboxStage: document.querySelector('#lightboxStage'),
  lightboxImage: document.querySelector('#lightboxImage'),
  lightboxFileName: document.querySelector('#lightboxFileName'),
  lightboxFileSize: document.querySelector('#lightboxFileSize'),
  lightboxDownloadLink: document.querySelector('#lightboxDownloadLink'),
  closeImageLightbox: document.querySelector('#closeImageLightbox'),
  toast: document.querySelector('#toast')
};

const state = {
  files: [],
  texts: [],
  loadState: 'loading',
  activeFilter: 'all',
  searchQuery: '',
  lightboxFile: null,
  expandedTextIds: new Set(),
  copiedKeys: new Set(),
  copiedTimers: new Map(),
  toastTimer: null
};

function showToast(message) {
  clearTimeout(state.toastTimer);
  elements.toast.textContent = message;
  elements.toast.hidden = false;
  state.toastTimer = setTimeout(() => {
    elements.toast.hidden = true;
  }, 2400);
}

function flashCopied(key, onChange) {
  clearTimeout(state.copiedTimers.get(key));
  state.copiedKeys.add(key);
  onChange();
  const timer = setTimeout(() => {
    state.copiedKeys.delete(key);
    state.copiedTimers.delete(key);
    onChange();
  }, 1600);
  state.copiedTimers.set(key, timer);
}

function showLoadingList() {
  if (document.querySelector('#loadingList')) return;
  const loadingList = document.createElement('div');
  loadingList.className = 'loading-list';
  loadingList.id = 'loadingList';
  loadingList.setAttribute('aria-label', t('loadingAria'));

  for (let index = 0; index < 3; index += 1) {
    const row = document.createElement('div');
    row.className = 'loading-row';
    loadingList.append(row);
  }

  elements.loadingMount.replaceChildren(loadingList);
}

function removeLoadingList() {
  document.querySelector('#loadingList')?.remove();
}

function triggerDownload(file) {
  const anchor = document.createElement('a');
  anchor.href = file.downloadUrl;
  anchor.download = file.name;
  anchor.rel = 'noopener';
  document.body.append(anchor);
  anchor.click();
  anchor.remove();
}

function filteredCollections() {
  const query = state.searchQuery.trim().toLowerCase();
  if (!query) {
    return { files: state.files, texts: state.texts };
  }
  return {
    files: state.files.filter((file) => String(file.name || '').toLowerCase().includes(query)),
    texts: state.texts.filter((item) => String(item.text || '').toLowerCase().includes(query))
  };
}

function openImageLightbox(file) {
  state.lightboxFile = file;
  elements.lightboxImage.src = inlinePreviewUrl(file.downloadUrl);
  elements.lightboxImage.alt = file.name;
  elements.lightboxFileName.textContent = file.name;
  elements.lightboxFileSize.textContent = formatBytes(file.size);
  elements.lightboxDownloadLink.href = file.downloadUrl;
  elements.lightboxDownloadLink.download = file.name;
  elements.imageLightbox.hidden = false;
  document.body.classList.add('lightbox-open');
  elements.closeImageLightbox.focus();
}

function closeImageLightbox() {
  state.lightboxFile = null;
  elements.imageLightbox.hidden = true;
  elements.lightboxImage.removeAttribute('src');
  document.body.classList.remove('lightbox-open');
}

function createCategoryIconTile(file) {
  const category = fileCategory(file);
  const icon = document.createElement('div');
  icon.className = `file-icon cat-${category}`;
  icon.append(createIconElement(FILE_ICONS[category] || 'file'));
  return icon;
}

function createFileLeadingElement(file) {
  if (!isPreviewableImage(file) || !file.downloadUrl) {
    return createCategoryIconTile(file);
  }
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'file-thumb-button';
  button.title = t('previewImage', { name: file.name });
  button.setAttribute('aria-label', t('previewImage', { name: file.name }));
  const img = document.createElement('img');
  img.className = 'file-thumb-img';
  img.src = inlinePreviewUrl(file.downloadUrl);
  img.alt = '';
  img.loading = 'lazy';
  img.addEventListener('error', () => {
    button.replaceWith(createCategoryIconTile(file));
  }, { once: true });
  button.append(img);
  button.addEventListener('click', () => openImageLightbox(file));
  return button;
}

function renderBatchBar() {
  const isReady = state.loadState === 'ready';
  const hasTexts = state.texts.length > 0;
  const hasFiles = state.files.length > 0;

  elements.batchBar.hidden = !isReady || (!hasTexts && !hasFiles);
  elements.copyAllButton.hidden = !hasTexts;
  elements.copyAllButton.disabled = !hasTexts;
  elements.downloadAllButton.hidden = !hasFiles;
  elements.downloadAllButton.disabled = !hasFiles;

  const copiedAll = state.copiedKeys.has('copy-all');
  elements.copyAllButton.classList.toggle('copied', copiedAll);
  elements.copyAllIcon.replaceChildren(createIconElement(copiedAll ? 'check' : 'copy'));
  elements.copyAllLabel.textContent = t(copiedAll ? 'copied' : 'copyAll');
}

function renderControls(filtered) {
  const isReady = state.loadState === 'ready';
  const totalRaw = state.files.length + state.texts.length;
  const showFilter = isReady && state.files.length > 0 && state.texts.length > 0;
  const showSearch = isReady && totalRaw >= SEARCH_THRESHOLD;

  if (!showFilter) {
    state.activeFilter = 'all';
  }
  if (!showSearch && state.searchQuery) {
    state.searchQuery = '';
    elements.searchInput.value = '';
  }

  elements.controlsStack.hidden = !showFilter && !showSearch;
  elements.filterBar.hidden = !showFilter;
  elements.searchBar.hidden = !showSearch;
  elements.clearSearchButton.hidden = !state.searchQuery;

  if (showFilter) {
    elements.filterCountAll.textContent = String(filtered.files.length + filtered.texts.length);
    elements.filterCountText.textContent = String(filtered.texts.length);
    elements.filterCountFiles.textContent = String(filtered.files.length);
    elements.filterBar.querySelectorAll('[data-filter]').forEach((button) => {
      button.setAttribute('aria-pressed', String(button.dataset.filter === state.activeFilter));
    });
  }
}

async function copySingleText(textItem, button) {
  if (button) button.disabled = true;
  try {
    await copyToClipboard(textItem.text);
    flashCopied(`text:${textItem.id}`, renderView);
    showToast(t('copiedToPhone'));
  } catch {
    showToast(t('copyFailedManual'));
  } finally {
    if (button) button.disabled = false;
  }
}

function renderTexts(texts) {
  const hasTexts = texts.length > 0;
  const visible = state.loadState === 'ready' && hasTexts && (state.activeFilter === 'all' || state.activeFilter === 'text');
  elements.textPanel.hidden = !visible;

  elements.textSummary.textContent = texts.length === 1
    ? t('textSummarySingle')
    : t('textSummary', { count: texts.length });

  elements.textList.replaceChildren();
  if (!visible) return;

  for (const textItem of texts) {
    const copied = state.copiedKeys.has(`text:${textItem.id}`);
    const row = document.createElement('div');
    row.className = `text-item${copied ? ' copied' : ''}`;
    row.setAttribute('role', 'listitem');

    const copyCol = document.createElement('div');
    copyCol.className = 'text-item-copy';

    const collapsible = shouldCollapseText(textItem.text, { maxChars: 240, maxLines: 4 });
    const expanded = state.expandedTextIds.has(textItem.id);
    const body = document.createElement('p');
    body.className = `text-item-body${collapsible && !expanded ? ' clamped' : ''}`;
    body.textContent = textItem.text;
    copyCol.append(body);

    const urls = extractUrls(textItem.text);
    if (urls.length > 0) {
      const chips = document.createElement('div');
      chips.className = 'url-chips';
      for (const link of urls) {
        const anchor = document.createElement('a');
        anchor.className = 'url-chip';
        anchor.href = link.href;
        anchor.target = '_blank';
        anchor.rel = 'noopener noreferrer';
        anchor.title = `${t('openLink')}: ${link.href}`;
        anchor.append(createIconElement('link'));
        const labelSpan = document.createElement('span');
        labelSpan.textContent = link.label;
        anchor.append(labelSpan);
        chips.append(anchor);
      }
      copyCol.append(chips);
    }

    if (collapsible) {
      const toggleBtn = document.createElement('button');
      toggleBtn.type = 'button';
      toggleBtn.className = 'text-expand-button';
      toggleBtn.setAttribute('aria-expanded', String(expanded));
      toggleBtn.append(
        document.createTextNode(t(expanded ? 'showLess' : 'showMore')),
        createIconElement(expanded ? 'chevron-up' : 'chevron-down')
      );
      toggleBtn.addEventListener('click', (event) => {
        event.stopPropagation();
        if (state.expandedTextIds.has(textItem.id)) state.expandedTextIds.delete(textItem.id);
        else state.expandedTextIds.add(textItem.id);
        renderView();
      });
      copyCol.append(toggleBtn);
    }

    const meta = document.createElement('div');
    meta.className = 'item-meta';
    const lengthSpan = document.createElement('span');
    lengthSpan.textContent = t('characters', { count: textItem.text.length.toLocaleString() });
    const dateSpan = document.createElement('span');
    dateSpan.textContent = translator.formatDate(textItem.createdAt, { includeTime: false });
    meta.append(lengthSpan, dateSpan);
    copyCol.append(meta);

    const copyButton = document.createElement('button');
    copyButton.type = 'button';
    copyButton.className = `text-copy${copied ? ' copied' : ''}`;
    copyButton.title = t(copied ? 'copied' : 'copyText');
    copyButton.setAttribute('aria-label', t(copied ? 'copied' : 'copyText'));
    copyButton.append(createIconElement(copied ? 'check' : 'copy'));
    copyButton.addEventListener('click', (event) => {
      event.stopPropagation();
      copySingleText(textItem, copyButton);
    });

    row.addEventListener('click', (event) => {
      if (event.target.closest('a, button')) return;
      if (hasActiveTextSelection()) return;
      copySingleText(textItem, copyButton);
    });

    row.append(copyCol, copyButton);
    elements.textList.append(row);
  }
}

function renderFiles(files) {
  const hasFiles = files.length > 0;
  const visible = state.loadState === 'ready' && hasFiles && (state.activeFilter === 'all' || state.activeFilter === 'files');
  elements.filePanel.hidden = !visible;

  const totalSize = formatBytes(files.reduce((sum, file) => sum + (file.size || 0), 0));
  if (!hasFiles) {
    elements.summary.textContent = t('emptyShare');
  } else if (files.length === 1) {
    elements.summary.textContent = t('filesSummarySingle', { size: totalSize });
  } else {
    elements.summary.textContent = t('filesSummary', { count: files.length, size: totalSize });
  }

  elements.fileList.replaceChildren();
  if (!visible) return;

  for (const file of files) {
    const row = document.createElement('div');
    row.className = 'file-row';
    row.setAttribute('role', 'listitem');

    const leading = createFileLeadingElement(file);

    const copyCol = document.createElement('div');
    copyCol.className = 'file-copy';
    const name = document.createElement('div');
    name.className = 'file-name';
    name.textContent = file.name;
    name.title = file.name;
    const meta = document.createElement('div');
    meta.className = 'item-meta';
    const size = document.createElement('span');
    size.textContent = formatBytes(file.size);
    const date = document.createElement('span');
    date.textContent = translator.formatDate(file.createdAt, { includeTime: false });
    meta.append(size, date);
    copyCol.append(name, meta);

    const download = document.createElement('a');
    download.className = 'file-download';
    download.href = file.downloadUrl;
    download.download = file.name;
    download.title = t('downloadNamed', { name: file.name });
    download.setAttribute('aria-label', t('downloadNamed', { name: file.name }));
    download.append(createIconElement('download'));

    row.append(leading, copyCol, download);
    elements.fileList.append(row);
  }
}

function renderView() {
  const isReady = state.loadState === 'ready';
  const isError = state.loadState === 'error';
  const isEmpty = isReady && state.files.length === 0 && state.texts.length === 0;
  const filtered = filteredCollections();
  const hasSearchQuery = Boolean(state.searchQuery.trim());
  const noSearchMatches = isReady && !isEmpty && hasSearchQuery && filtered.files.length === 0 && filtered.texts.length === 0;

  elements.refreshButton.classList.toggle('spinning', state.loadState === 'loading');
  elements.refreshButton.disabled = state.loadState === 'loading';
  elements.emptyState.hidden = !isEmpty;
  elements.errorState.hidden = !isError;
  elements.emptySearchState.hidden = !noSearchMatches;

  renderBatchBar();
  renderControls(filtered);
  renderTexts(filtered.texts);
  renderFiles(filtered.files);
}

async function loadContent({ notify = false } = {}) {
  const hadContent = state.files.length > 0 || state.texts.length > 0;
  state.loadState = 'loading';
  elements.refreshButton.classList.add('spinning');
  elements.refreshButton.disabled = true;

  if (!hadContent) {
    elements.emptyState.hidden = true;
    elements.errorState.hidden = true;
    elements.emptySearchState.hidden = true;
    elements.batchBar.hidden = true;
    elements.controlsStack.hidden = true;
    elements.textPanel.hidden = true;
    elements.filePanel.hidden = true;
    showLoadingList();
  }

  try {
    const [filesResponse, textsResponse] = await Promise.all([
      fetch(API_PATH, { cache: 'no-store' }),
      fetch(TEXT_API_PATH, { cache: 'no-store' })
    ]);
    if (!filesResponse.ok) throw new Error(`HTTP ${filesResponse.status}`);
    if (!textsResponse.ok) throw new Error(`HTTP ${textsResponse.status}`);

    const [filesPayload, textsPayload] = await Promise.all([
      filesResponse.json(),
      textsResponse.json()
    ]);

    state.files = Array.isArray(filesPayload.files) ? filesPayload.files : [];
    state.texts = Array.isArray(textsPayload.texts) ? textsPayload.texts : [];
    state.loadState = 'ready';
    if (notify) showToast(t('listRefreshed'));
  } catch {
    state.loadState = 'error';
  } finally {
    removeLoadingList();
    renderView();
  }
}

async function copyAllTexts() {
  if (state.texts.length === 0) return;
  const combined = state.texts.map((item) => item.text).join('\n\n');
  try {
    await copyToClipboard(combined);
    flashCopied('copy-all', renderBatchBar);
    showToast(state.texts.length === 1
      ? t('copyAllSuccessSingle')
      : t('copyAllSuccess', { count: state.texts.length }));
  } catch {
    showToast(t('copyAllFailed'));
  }
}

async function downloadAll() {
  if (state.files.length === 0) return;
  if (state.files.length > 1) {
    showToast(t('multipleDownloads'));
  }
  for (const [index, file] of state.files.entries()) {
    triggerDownload(file);
    if (index < state.files.length - 1) {
      await new Promise((resolve) => setTimeout(resolve, 280));
    }
  }
}

function clearSearch() {
  state.searchQuery = '';
  elements.searchInput.value = '';
  renderView();
}

function syncUrlLanguage(language) {
  try {
    const url = new URL(window.location.href);
    if (!url.searchParams.has('lang')) return;
    url.searchParams.set('lang', language);
    window.history.replaceState(null, '', url.toString());
  } catch {
    // Ignore history API restrictions in opaque origins.
  }
}

function applyLanguage(language, { persist = true } = {}) {
  translator.setLanguage(language);
  if (persist) {
    localStorage.setItem(LANGUAGE_STORAGE_KEY, translator.language);
    syncUrlLanguage(translator.language);
  }
  applyStaticTranslations(translator);
  document.title = t('pageTitle');
  elements.brandLink.setAttribute('aria-label', t('homeLabel'));
  renderView();
}

elements.downloadAllButton.addEventListener('click', downloadAll);
elements.copyAllButton.addEventListener('click', copyAllTexts);
elements.refreshButton.addEventListener('click', () => loadContent({ notify: true }));
elements.emptyRefreshButton.addEventListener('click', () => loadContent({ notify: true }));
elements.errorRefreshButton.addEventListener('click', () => loadContent({ notify: true }));

elements.searchInput.addEventListener('input', () => {
  state.searchQuery = elements.searchInput.value;
  renderView();
});
elements.clearSearchButton.addEventListener('click', () => {
  clearSearch();
  elements.searchInput.focus();
});
elements.clearSearchEmptyButton.addEventListener('click', clearSearch);

elements.filterBar.addEventListener('click', (event) => {
  const button = event.target.closest('[data-filter]');
  if (!button) return;
  state.activeFilter = button.dataset.filter;
  renderView();
});

elements.languageSwitch.addEventListener('click', (event) => {
  const button = event.target.closest('[data-language]');
  if (!button) return;
  applyLanguage(button.dataset.language);
});

elements.closeImageLightbox.addEventListener('click', closeImageLightbox);
elements.imageLightbox.addEventListener('click', (event) => {
  if (event.target === elements.imageLightbox || event.target === elements.lightboxStage) {
    closeImageLightbox();
  }
});
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && state.lightboxFile) {
    closeImageLightbox();
  }
});

hydrateIcons(document);
applyLanguage(translator.language, { persist: false });
loadContent();
