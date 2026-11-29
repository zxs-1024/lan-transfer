'use strict';

function getActiveAddress(state) {
  const addresses = state.info?.addresses || [];
  if (addresses.length === 0) return null;
  const selected = addresses.find((entry) => entry.url === state.selectedAddressUrl);
  return selected || addresses[0];
}

function getActiveShareUrl(state) {
  const active = getActiveAddress(state);
  if (active) return absoluteShareUrl(active.url);
  if (state.info?.shareUrl) return absoluteShareUrl(state.info.shareUrl);
  return '';
}

function buildQrSvgElement(value, t, onError) {
  if (typeof qrcode !== 'function') return null;
  try {
    const code = qrcode(0, 'M');
    code.addData(value);
    code.make();
    const svgText = code.createSvgTag({ cellSize: 4, margin: 0, scalable: true });
    const parser = new DOMParser();
    const doc = parser.parseFromString(svgText, 'image/svg+xml');
    const svg = doc.documentElement;
    if (!svg || svg.nodeName.toLowerCase() !== 'svg') {
      throw new Error('Invalid SVG');
    }
    svg.classList.add('qr-svg');
    svg.setAttribute('role', 'img');
    svg.setAttribute('aria-label', t('qrLabel'));
    return document.importNode(svg, true);
  } catch (error) {
    if (typeof onError === 'function') onError(t('qrFailed', { message: error.message }));
    return null;
  }
}

function renderAddressChips(container, state, t, onSelectAddress) {
  const addresses = state.info?.addresses || [];
  const activeAddress = getActiveAddress(state);
  container.replaceChildren();
  if (addresses.length <= 1) {
    container.hidden = true;
    return;
  }

  for (const entry of addresses) {
    const chip = document.createElement('button');
    chip.type = 'button';
    chip.className = 'address-chip';
    const isSelected = activeAddress && entry.url === activeAddress.url;
    chip.setAttribute('aria-pressed', String(Boolean(isSelected)));
    const label = `${entry.interface} · ${entry.address}`;
    chip.textContent = label;
    chip.title = t('switchAddress', { address: label });
    chip.setAttribute('aria-label', t('switchAddress', { address: label }));
    chip.addEventListener('click', () => onSelectAddress(entry.url));
    container.append(chip);
  }
  container.hidden = false;
}

function renderStatus(elements, state, t) {
  const active = getActiveAddress(state);
  const isOffline = state.connectionStatus === 'error';
  const isLocalOnly = state.connectionStatus === 'local-only';
  const isConnecting = state.connectionStatus === 'connecting';

  elements.statusPill.classList.remove('ready', 'connecting', 'local-only', 'error');
  if (state.connectionStatus === 'connected') {
    elements.statusPill.classList.add('ready');
    const suffix = active?.interface ? ` · ${active.interface}` : '';
    elements.statusPillText.textContent = `${t('statusReady')}${suffix}`;
  } else if (isLocalOnly) {
    elements.statusPill.classList.add('local-only');
    elements.statusPillText.textContent = t('statusLocalOnly');
  } else if (isOffline) {
    elements.statusPill.classList.add('error');
    elements.statusPillText.textContent = t('statusOffline');
  } else {
    elements.statusPill.classList.add('connecting');
    elements.statusPillText.textContent = t('statusConnecting');
  }

  elements.offlineView.hidden = !isOffline;
  elements.connectedWorkspace.hidden = isOffline;

  if (isOffline) {
    elements.offlineTitle.textContent = t('disconnectedTitle');
    elements.offlineDetail.textContent = state.errorIsOffline
      ? t('offlineDetail')
      : (state.errorDetail || t('offlineDetail'));
    const cmdCopied = state.copiedKeys.has('start-command');
    elements.copyCommandButton.classList.toggle('copied', cmdCopied);
    elements.copyCommandIcon.replaceChildren(createIconElement(cmdCopied ? 'check' : 'copy'));
    elements.copyCommandLabel.textContent = t(cmdCopied ? 'copied' : 'copyCommand');
  }

  elements.localOnlyBanner.hidden = !(isLocalOnly || isConnecting);
  if (isConnecting) {
    elements.noticeTitle.textContent = t('connectingTitle');
    elements.noticeDetail.textContent = t('connectingDetail');
  } else if (isLocalOnly) {
    elements.noticeTitle.textContent = t('localOnlyTitle');
    elements.noticeDetail.textContent = t('localOnlyDetail');
  }

  const connected = state.connectionStatus === 'connected' || isLocalOnly;
  elements.addButton.disabled = state.uploading || !connected;
  elements.dropBarTrigger.disabled = state.uploading || !connected;
  elements.refreshButton.disabled = state.refreshing;
  elements.refreshButton.classList.toggle('spinning', state.refreshing);
}

function renderConnectDock(elements, state, t, callbacks) {
  const connected = Boolean(state.info);
  const lanAvailable = Boolean(state.info?.lanAvailable);
  const shareUrl = connected ? getActiveShareUrl(state) : '';
  const showQr = connected && lanAvailable && Boolean(shareUrl);

  elements.shareUrl.textContent = shareUrl || t('notConnected');
  elements.shareUrl.title = shareUrl || t('notConnected');
  elements.copyButton.disabled = !shareUrl;
  elements.openButton.disabled = !shareUrl;
  elements.shareActions.classList.toggle('disabled', !shareUrl);
  elements.qrThumbButton.disabled = !showQr;
  elements.qrExpandBadge.hidden = !showQr;

  const linkCopied = state.copiedKeys.has('share-link');
  elements.copyButton.classList.toggle('copied', linkCopied);
  elements.copyButtonIcon.replaceChildren(createIconElement(linkCopied ? 'check' : 'copy'));
  elements.copyButtonLabel.textContent = t(linkCopied ? 'copied' : 'copyLink');

  if (!showQr) {
    elements.qrPlaceholderText.textContent = state.connectionStatus === 'connecting'
      ? t('qrConnecting')
      : t('qrNoLan');
    elements.qrPlaceholder.hidden = false;
    elements.qrThumbCanvas.replaceChildren(elements.qrPlaceholder);
  } else {
    const svg = buildQrSvgElement(shareUrl, t, callbacks.onError);
    if (svg) elements.qrThumbCanvas.replaceChildren(svg);
  }

  renderAddressChips(elements.addresses, state, t, callbacks.onSelectAddress);

  if (!showQr) {
    state.qrLightboxOpen = false;
  }
  elements.qrLightbox.hidden = !state.qrLightboxOpen;
  if (state.qrLightboxOpen && showQr) {
    const largeSvg = buildQrSvgElement(shareUrl, t, callbacks.onError);
    if (largeSvg) elements.qrLightboxCanvas.replaceChildren(largeSvg);
    elements.qrLightboxUrl.textContent = shareUrl;
    renderAddressChips(elements.qrLightboxAddresses, state, t, callbacks.onSelectAddress);
    elements.lightboxCopyButton.classList.toggle('copied', linkCopied);
    elements.lightboxCopyIcon.replaceChildren(createIconElement(linkCopied ? 'check' : 'copy'));
    elements.lightboxCopyLabel.textContent = t(linkCopied ? 'copied' : 'copyLink');
  }
}

function renderTabs(elements, state) {
  const isFiles = state.activeTab !== 'text';
  elements.tabFilesButton.setAttribute('aria-selected', String(isFiles));
  elements.tabTextButton.setAttribute('aria-selected', String(!isFiles));
  elements.tabFilesCount.textContent = String(state.visibleFiles.length);
  elements.tabTextCount.textContent = String(state.visibleTexts.length);
  elements.filesPane.hidden = !isFiles;
  elements.textPane.hidden = isFiles;
}

function renderClearControl(container, { kind, count, disabled, pendingClear, promptKey, t, onRequest, onConfirm, onCancel }) {
  container.replaceChildren();
  if (count === 0) {
    container.hidden = true;
    return;
  }
  container.hidden = false;

  if (pendingClear === kind) {
    const label = document.createElement('span');
    label.className = 'inline-confirm-label';
    label.textContent = t(promptKey);

    const confirmBtn = document.createElement('button');
    confirmBtn.type = 'button';
    confirmBtn.className = 'inline-confirm-button confirm-danger';
    confirmBtn.textContent = t('confirm');
    confirmBtn.disabled = disabled;
    confirmBtn.addEventListener('click', onConfirm);

    const cancelBtn = document.createElement('button');
    cancelBtn.type = 'button';
    cancelBtn.className = 'inline-confirm-button';
    cancelBtn.textContent = t('cancel');
    cancelBtn.addEventListener('click', onCancel);

    container.append(label, confirmBtn, cancelBtn);
    return;
  }

  const clearBtn = document.createElement('button');
  clearBtn.type = 'button';
  clearBtn.className = 'ghost-button danger';
  clearBtn.textContent = t('clearAll');
  clearBtn.disabled = disabled;
  clearBtn.addEventListener('click', onRequest);
  container.append(clearBtn);
}

function renderCharCounter(elements, state, t) {
  const length = elements.textInput.value.length;
  const max = state.maxTextLength;
  elements.charCounter.textContent = t('charCounter', {
    current: length.toLocaleString(),
    max: max.toLocaleString()
  });
  elements.charCounter.classList.toggle('warning', length >= Math.floor(max * 0.85) && length < max);
  elements.charCounter.classList.toggle('danger', length >= max);
}

function createRowActionButton({ className = '', iconName, label, copied = false, disabled = false, onClick }) {
  const button = document.createElement('button');
  button.type = 'button';
  button.className = `row-action-button${className ? ` ${className}` : ''}${copied ? ' copied' : ''}`;
  button.title = label;
  button.setAttribute('aria-label', label);
  button.disabled = disabled;
  button.append(createIconElement(copied ? 'check' : iconName));
  button.addEventListener('click', (event) => {
    event.stopPropagation();
    onClick();
  });
  return button;
}

function createInlineRowConfirm({ disabled, t, onConfirm, onCancel }) {
  const wrap = document.createElement('div');
  wrap.className = 'row-actions';

  const confirmBtn = document.createElement('button');
  confirmBtn.type = 'button';
  confirmBtn.className = 'inline-confirm-button confirm-danger';
  confirmBtn.textContent = t('confirmRemoveShort');
  confirmBtn.disabled = disabled;
  confirmBtn.addEventListener('click', (event) => {
    event.stopPropagation();
    onConfirm();
  });

  const cancelBtn = document.createElement('button');
  cancelBtn.type = 'button';
  cancelBtn.className = 'row-action-button';
  cancelBtn.title = t('cancel');
  cancelBtn.setAttribute('aria-label', t('cancel'));
  cancelBtn.append(createIconElement('x'));
  cancelBtn.addEventListener('click', (event) => {
    event.stopPropagation();
    onCancel();
  });

  wrap.append(confirmBtn, cancelBtn);
  return wrap;
}

function createCategoryIconTile(file) {
  const category = fileCategory(file);
  const icon = document.createElement('div');
  icon.className = `file-icon cat-${category}`;
  icon.append(createIconElement(FILE_ICONS[category] || 'file'));
  return icon;
}

function createFileThumbnail(file) {
  if (!isPreviewableImage(file) || !file.downloadUrl) {
    return createCategoryIconTile(file);
  }
  const wrap = document.createElement('div');
  wrap.className = 'file-thumb-wrap';
  const img = document.createElement('img');
  img.className = 'file-thumb-img';
  img.src = absoluteShareUrl(inlinePreviewUrl(file.downloadUrl));
  img.alt = '';
  img.loading = 'lazy';
  img.addEventListener('error', () => {
    wrap.replaceWith(createCategoryIconTile(file));
  }, { once: true });
  wrap.append(img);
  return wrap;
}

function renderTexts(elements, state, translator, callbacks) {
  const t = (key, values) => translator.t(key, values);
  const count = state.visibleTexts.length;
  const connected = Boolean(state.info);

  elements.textList.replaceChildren();
  elements.textEmpty.hidden = count > 0;
  elements.textLimit.textContent = t(state.autoAddText ? 'autoAddHintOn' : 'autoAddHintOff');
  elements.shortcutHint.textContent = state.autoAddText
    ? (isMacPlatform() ? '⌘V' : 'Ctrl+V')
    : (isMacPlatform() ? '⌘↵' : 'Ctrl+Enter');
  elements.autoAddToggle.checked = state.autoAddText;
  elements.addTextButton.hidden = state.autoAddText;
  elements.addTextButton.disabled = state.addingText || !connected;
  elements.pasteTextButton.disabled = state.addingText || !connected;
  renderCharCounter(elements, state, t);

  renderClearControl(elements.clearTextsControl, {
    kind: 'texts',
    count,
    disabled: state.clearingTexts || !connected,
    pendingClear: state.pendingClear,
    promptKey: 'confirmClearTexts',
    t,
    onRequest: () => callbacks.onRequestClear('texts'),
    onConfirm: () => callbacks.onConfirmClearTexts(),
    onCancel: () => callbacks.onCancelConfirm()
  });

  for (const textItem of state.visibleTexts) {
    const copied = state.copiedKeys.has(`text:${textItem.id}`);
    const row = document.createElement('div');
    row.className = `text-card${copied ? ' copied' : ''}`;
    row.setAttribute('role', 'listitem');
    row.addEventListener('click', (event) => {
      if (event.target.closest('a, button')) return;
      if (hasActiveTextSelection()) return;
      callbacks.onCopyText(textItem);
    });

    const copyCol = document.createElement('div');
    copyCol.className = 'text-copy-col';

    const collapsible = shouldCollapseText(textItem.text, { maxChars: 160, maxLines: 3 });
    const expanded = state.expandedTextIds.has(textItem.id);
    const preview = document.createElement('p');
    preview.className = `text-preview${collapsible && !expanded ? ' clamped' : ''}`;
    preview.textContent = textItem.text;
    copyCol.append(preview);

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
        anchor.addEventListener('click', (event) => {
          event.preventDefault();
          event.stopPropagation();
          callbacks.onOpenUrl(link.href);
        });
        chips.append(anchor);
      }
      copyCol.append(chips);
    }

    if (collapsible) {
      const toggleBtn = document.createElement('button');
      toggleBtn.type = 'button';
      toggleBtn.className = 'text-expand-button';
      toggleBtn.textContent = t(expanded ? 'showLess' : 'showMore');
      toggleBtn.setAttribute('aria-expanded', String(expanded));
      toggleBtn.addEventListener('click', (event) => {
        event.stopPropagation();
        callbacks.onToggleExpandText(textItem.id);
      });
      copyCol.append(toggleBtn);
    }

    const meta = document.createElement('div');
    meta.className = 'text-row-meta';
    meta.textContent = `${t('chars', { count: textItem.text.length.toLocaleString() })} · ${translator.formatDate(textItem.createdAt)}`;
    copyCol.append(meta);

    const isPendingDelete = state.pendingDelete?.kind === 'text' && state.pendingDelete.id === textItem.id;
    let actions;
    if (isPendingDelete) {
      actions = createInlineRowConfirm({
        disabled: state.busyIds.has(textItem.id),
        t,
        onConfirm: () => callbacks.onConfirmDeleteText(textItem),
        onCancel: () => callbacks.onCancelConfirm()
      });
    } else {
      actions = document.createElement('div');
      actions.className = 'row-actions';
      const copyBtn = createRowActionButton({
        iconName: 'copy',
        label: t(copied ? 'copied' : 'copyTextToComputer'),
        copied,
        onClick: () => callbacks.onCopyText(textItem)
      });
      const deleteBtn = createRowActionButton({
        className: 'delete-action',
        iconName: 'trash-2',
        label: t('deleteText'),
        disabled: state.busyIds.has(textItem.id),
        onClick: () => callbacks.onRequestDelete('text', textItem.id)
      });
      actions.append(copyBtn, deleteBtn);
    }

    row.append(copyCol, actions);
    elements.textList.append(row);
  }
}

function renderUploadProgress(elements, state, t) {
  elements.uploadState.hidden = !state.uploading;
  if (!state.uploading) return;

  const { totalFiles, completedFiles, currentFileName, percent } = state.uploadProgress;
  if (totalFiles > 1) {
    const activeIndex = Math.min(completedFiles + 1, totalFiles);
    elements.uploadName.textContent = t('uploadingBatch', { current: activeIndex, total: totalFiles });
  } else if (currentFileName) {
    elements.uploadName.textContent = t('uploadingFile', { name: currentFileName });
  } else {
    elements.uploadName.textContent = t('uploading');
  }
  const safePercent = Math.max(0, Math.min(100, Math.round(percent)));
  elements.uploadProgress.textContent = `${safePercent}%`;
  elements.progressBar.style.width = `${safePercent}%`;
}

function renderFiles(elements, state, translator, callbacks) {
  const t = (key, values) => translator.t(key, values);
  const count = state.visibleFiles.length;
  const connected = Boolean(state.info);

  elements.fileList.replaceChildren();
  elements.emptyState.hidden = count > 0;
  elements.emptyState.classList.toggle('pending-upload', state.uploading && count === 0);

  if (state.uploading && count === 0) {
    elements.emptyTitle.textContent = t('receivingFiles');
    elements.emptyHint.textContent = t('receivingFilesHint');
  } else {
    elements.emptyTitle.textContent = t('fileEmpty');
    elements.emptyHint.textContent = t('fileEmptyHint');
  }

  renderClearControl(elements.clearFilesControl, {
    kind: 'files',
    count,
    disabled: state.uploading || state.clearingFiles || !connected,
    pendingClear: state.pendingClear,
    promptKey: 'confirmClearFiles',
    t,
    onRequest: () => callbacks.onRequestClear('files'),
    onConfirm: () => callbacks.onConfirmClearFiles(),
    onCancel: () => callbacks.onCancelConfirm()
  });

  renderUploadProgress(elements, state, t);

  for (const file of state.visibleFiles) {
    const row = document.createElement('div');
    row.className = 'file-row';
    row.setAttribute('role', 'listitem');

    const leading = createFileThumbnail(file);

    const copyCol = document.createElement('div');
    copyCol.className = 'file-copy';
    const name = document.createElement('div');
    name.className = 'file-name';
    name.textContent = file.name;
    name.title = file.name;
    const meta = document.createElement('div');
    meta.className = 'file-meta';
    meta.textContent = `${formatBytes(file.size)} · ${translator.formatDate(file.createdAt)}`;
    copyCol.append(name, meta);

    const isPendingDelete = state.pendingDelete?.kind === 'file' && state.pendingDelete.id === file.id;
    let actions;
    if (isPendingDelete) {
      actions = createInlineRowConfirm({
        disabled: state.uploading || state.busyIds.has(file.id),
        t,
        onConfirm: () => callbacks.onConfirmDeleteFile(file),
        onCancel: () => callbacks.onCancelConfirm()
      });
    } else {
      actions = document.createElement('div');
      actions.className = 'row-actions';
      const downloadBtn = createRowActionButton({
        iconName: 'download',
        label: t('downloadFile', { name: file.name }),
        disabled: state.uploading,
        onClick: () => callbacks.onDownloadFile(file)
      });
      const deleteBtn = createRowActionButton({
        className: 'delete-action',
        iconName: 'trash-2',
        label: t('deleteFile', { name: file.name }),
        disabled: state.uploading || state.busyIds.has(file.id),
        onClick: () => callbacks.onRequestDelete('file', file.id)
      });
      actions.append(downloadBtn, deleteBtn);
    }

    row.append(leading, copyCol, actions);
    elements.fileList.append(row);
  }
}
