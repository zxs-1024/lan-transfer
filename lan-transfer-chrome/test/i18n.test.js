'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const ROOT = path.join(__dirname, '..');

function readProjectFile(relativePath) {
  return fs.readFileSync(path.join(ROOT, relativePath), 'utf8');
}

function loadCatalog(relativePath) {
  const source = readProjectFile(relativePath);
  const match = /const TRANSLATIONS = (\{[\s\S]*?\n\});/.exec(source);
  assert.ok(match, `${relativePath} should define TRANSLATIONS`);
  return Function(`"use strict"; return ${match[1]};`)();
}

function loadIconNames(relativePath) {
  const source = readProjectFile(relativePath);
  const match = /const ICON_SHAPES = (\{[\s\S]*?\n\});/.exec(source);
  assert.ok(match, `${relativePath} should define ICON_SHAPES`);
  return Object.keys(Function(`"use strict"; return ${match[1]};`)());
}

function placeholdersFor(template) {
  return Array.from(String(template).matchAll(/\{(\w+)\}/g), (match) => match[1]).sort();
}

function collectDynamicTranslationKeys(source) {
  const keys = new Set();
  for (const match of source.matchAll(/\bt\(\s*'([A-Za-z0-9_]+)'/g)) {
    keys.add(match[1]);
  }
  for (const match of source.matchAll(/\bt\([^)]*\?\s*'([A-Za-z0-9_]+)'\s*:\s*'([A-Za-z0-9_]+)'/g)) {
    keys.add(match[1]);
    keys.add(match[2]);
  }
  for (const match of source.matchAll(/promptKey:\s*'([A-Za-z0-9_]+)'/g)) {
    keys.add(match[1]);
  }
  for (const match of source.matchAll(/formatItemCount\([^,]+,\s*t,\s*'([A-Za-z0-9_]+)',\s*'([A-Za-z0-9_]+)'/g)) {
    keys.add(match[1]);
    keys.add(match[2]);
  }
  for (const match of source.matchAll(/(?:singleKey|pluralKey)\s*=\s*'([A-Za-z0-9_]+)'/g)) {
    keys.add(match[1]);
  }
  return keys;
}

test('extension and phone translation catalogs stay in sync with matching placeholders', () => {
  const extensionSource = readProjectFile('extension/i18n.js');
  const serverSource = readProjectFile('server/public/i18n.js');
  assert.equal(serverSource, extensionSource);

  const catalog = loadCatalog('extension/i18n.js');
  const enKeys = Object.keys(catalog.en).sort();
  const zhKeys = Object.keys(catalog.zh).sort();
  assert.deepEqual(zhKeys, enKeys);

  for (const key of enKeys) {
    assert.equal(typeof catalog.en[key], 'string');
    assert.equal(typeof catalog.zh[key], 'string');
    assert.ok(catalog.en[key].trim().length > 0, `en.${key} must not be empty`);
    assert.ok(catalog.zh[key].trim().length > 0, `zh.${key} must not be empty`);
    assert.deepEqual(
      placeholdersFor(catalog.zh[key]),
      placeholdersFor(catalog.en[key]),
      `Placeholder mismatch for key "${key}"`
    );
  }
});

test('extension and phone shared-ui utilities stay byte-for-byte in sync', () => {
  const extensionShared = readProjectFile('extension/shared-ui.js');
  const serverShared = readProjectFile('server/public/shared-ui.js');
  assert.equal(serverShared, extensionShared);
});

test('every static and dynamic translation key exists in both languages with no dead keys', () => {
  const translations = loadCatalog('extension/i18n.js');
  const referencedKeys = new Set();

  for (const page of ['extension/popup.html', 'server/public/share.html']) {
    const html = readProjectFile(page);
    for (const match of html.matchAll(/data-i18n(?:-placeholder|-title|-aria-label)?="([^"]+)"/g)) {
      referencedKeys.add(match[1]);
      assert.ok(translations.en[match[1]], `${page}: missing English key "${match[1]}"`);
      assert.ok(translations.zh[match[1]], `${page}: missing Chinese key "${match[1]}"`);
    }
  }

  const jsFiles = [
    'extension/api.js',
    'extension/render.js',
    'extension/popup.js',
    'server/public/share.js'
  ];
  for (const jsFile of jsFiles) {
    const source = readProjectFile(jsFile);
    for (const key of collectDynamicTranslationKeys(source)) {
      referencedKeys.add(key);
      assert.ok(translations.en[key], `${jsFile}: missing English key "${key}"`);
      assert.ok(translations.zh[key], `${jsFile}: missing Chinese key "${key}"`);
    }
  }

  const deadKeys = Object.keys(translations.en).filter((key) => !referencedKeys.has(key));
  assert.deepEqual(deadKeys, [], `Unused translation keys found: ${deadKeys.join(', ')}`);
});

test('every SVG icon referenced in HTML and JS exists in ICON_SHAPES', () => {
  const iconNames = new Set(loadIconNames('extension/shared-ui.js'));

  for (const page of ['extension/popup.html', 'server/public/share.html']) {
    const html = readProjectFile(page);
    for (const match of html.matchAll(/data-icon="([^"]+)"/g)) {
      assert.ok(iconNames.has(match[1]), `${page}: missing SVG icon "${match[1]}"`);
    }
  }

  for (const jsFile of ['extension/render.js', 'server/public/share.js']) {
    const source = readProjectFile(jsFile);
    for (const match of source.matchAll(/createIconElement\(\s*'([^']+)'/g)) {
      assert.ok(iconNames.has(match[1]), `${jsFile}: missing SVG icon "${match[1]}"`);
    }
    for (const match of source.matchAll(/iconName:\s*'([^']+)'/g)) {
      assert.ok(iconNames.has(match[1]), `${jsFile}: missing SVG icon "${match[1]}"`);
    }
  }
});

test('extension locale bundles identify the product in English and Chinese', () => {
  const manifest = JSON.parse(readProjectFile('extension/manifest.json'));
  assert.equal(manifest.default_locale, 'en');
  assert.equal(manifest.name, '__MSG_extensionName__');
  const english = JSON.parse(readProjectFile('extension/_locales/en/messages.json'));
  const chinese = JSON.parse(readProjectFile('extension/_locales/zh_CN/messages.json'));
  assert.equal(english.extensionName.message, 'LAN Transfer');
  assert.equal(chinese.extensionName.message, '邻传');
});

test('shared-ui helpers format bytes, classify file types, and collapse long texts consistently', () => {
  const context = vm.createContext({
    navigator: { platform: 'MacIntel' },
    window: { location: { search: '?lang=zh' } },
    URL,
    URLSearchParams
  });
  vm.runInContext(readProjectFile('extension/i18n.js'), context);
  vm.runInContext(readProjectFile('extension/shared-ui.js'), context);

  const result = vm.runInContext(`({
    urlLang: getUrlLanguage(),
    enGreeting: createTranslator('en').t('fileAdded', { count: 3 }),
    zhGreeting: createTranslator('zh').t('fileAdded', { count: 3 }),
    fallbackLang: createTranslator('fr').language,
    bytesZero: formatBytes(0),
    bytesSmall: formatBytes(512),
    bytesMb: formatBytes(27.1 * 1024 * 1024),
    catImg: fileCategory({ name: 'photo.heic', mime: '' }),
    catVid: fileCategory({ name: 'clip.mp4', mime: 'video/mp4' }),
    catAud: fileCategory({ name: 'song.m4a', mime: 'audio/mp4' }),
    catArc: fileCategory({ name: 'pack.zip', mime: 'application/zip' }),
    catDoc: fileCategory({ name: 'notes.pdf', mime: 'application/pdf' }),
    catDef: fileCategory({ name: 'blob.bin', mime: 'application/octet-stream' }),
    previewPng: isPreviewableImage({ name: 'shot.png', mime: 'image/png' }),
    previewSvg: isPreviewableImage({ name: 'icon.svg', mime: 'image/svg+xml' }),
    previewPdf: isPreviewableImage({ name: 'doc.pdf', mime: 'application/pdf' }),
    inlineUrl: inlinePreviewUrl('/s/tok/download/abc'),
    urls: extractUrls('Check https://example.com/docs?a=1，and http://192.168.1.5:3000/test. Also javascript:alert(1)'),
    shortText: shouldCollapseText('hello'),
    longText: shouldCollapseText('a'.repeat(241)),
    manyLines: shouldCollapseText('1\\n2\\n3\\n4\\n5')
  })`, context);

  assert.equal(result.urlLang, 'zh');
  assert.equal(result.enGreeting, 'Added 3 files');
  assert.equal(result.zhGreeting, '已添加 3 个文件');
  assert.equal(result.fallbackLang, 'en');
  assert.equal(result.bytesZero, '0 B');
  assert.equal(result.bytesSmall, '512 B');
  assert.equal(result.bytesMb, '27 MB');
  assert.equal(result.catImg, 'image');
  assert.equal(result.catVid, 'video');
  assert.equal(result.catAud, 'audio');
  assert.equal(result.catArc, 'archive');
  assert.equal(result.catDoc, 'document');
  assert.equal(result.catDef, 'default');
  assert.equal(result.previewPng, true);
  assert.equal(result.previewSvg, false);
  assert.equal(result.previewPdf, false);
  assert.equal(result.inlineUrl, '/s/tok/download/abc?inline=1');
  assert.equal(result.urls.length, 2);
  assert.equal(result.urls[0].href, 'https://example.com/docs?a=1');
  assert.equal(result.urls[1].href, 'http://192.168.1.5:3000/test');
  assert.equal(result.shortText, false);
  assert.equal(result.longText, true);
  assert.equal(result.manyLines, true);
});

test('auto-add defaults on, controls paste submission plus Add button visibility, and avoids window.confirm', () => {
  const popupSource = readProjectFile('extension/popup.js');
  const renderSource = readProjectFile('extension/render.js');
  const apiSource = readProjectFile('extension/api.js');

  assert.match(popupSource, /autoAddText: localStorage\.getItem\(AUTO_ADD_STORAGE_KEY\) !== 'false'/);
  assert.match(renderSource, /elements\.addTextButton\.hidden = state\.autoAddText/);
  assert.match(popupSource, /if \(!state\.autoAddText\) return;[\s\S]*?addText\(pasted\)/);
  assert.match(popupSource, /state\.autoAddText = elements\.autoAddToggle\.checked/);
  assert.match(popupSource, /localStorage\.setItem\(AUTO_ADD_STORAGE_KEY, String\(state\.autoAddText\)\)/);

  for (const [name, source] of [['popup.js', popupSource], ['render.js', renderSource], ['api.js', apiSource]]) {
    assert.doesNotMatch(source, /\bwindow\.confirm\b/, `${name} must use inline confirmation instead of window.confirm`);
  }
});

test('web UIs enforce dark mode, [hidden] safety, safe-area insets, readonly clipboard fallback, and script order', () => {
  const popupCss = readProjectFile('extension/popup.css');
  const shareCss = readProjectFile('server/public/share.css');
  const shareHtml = readProjectFile('server/public/share.html');
  const sharedUi = readProjectFile('server/public/shared-ui.js');

  assert.match(popupCss, /\[hidden\]\s*\{\s*display:\s*none\s*!important;\s*\}/);
  assert.match(shareCss, /\[hidden\]\s*\{\s*display:\s*none\s*!important;\s*\}/);
  assert.match(popupCss, /@media\s*\(prefers-color-scheme:\s*dark\)/);
  assert.match(shareCss, /@media\s*\(prefers-color-scheme:\s*dark\)/);
  assert.match(popupCss, /--on-accent:\s*#061B2B;/);
  assert.match(popupCss, /--on-danger:\s*#2A0808;/);
  assert.match(shareCss, /--on-accent:\s*#061B2B;/);
  assert.match(shareCss, /--on-accent-pill-bg:\s*rgba\(6,\s*27,\s*43,\s*0\.16\);/);

  assert.match(shareHtml, /viewport-fit=cover/);
  assert.match(shareCss, /env\(safe-area-inset-bottom\)/);
  assert.match(shareCss, /env\(safe-area-inset-top\)/);
  assert.match(sharedUi, /textarea\.readOnly\s*=\s*true/);

  const i18nIndex = shareHtml.indexOf('/s/__SHARE_TOKEN__/i18n.js');
  const sharedUiIndex = shareHtml.indexOf('/s/__SHARE_TOKEN__/shared-ui.js');
  const shareJsIndex = shareHtml.indexOf('/s/__SHARE_TOKEN__/share.js');
  assert.ok(i18nIndex > 0 && sharedUiIndex > i18nIndex && shareJsIndex > sharedUiIndex,
    'share.html must load i18n.js -> shared-ui.js -> share.js in order');
  assert.doesNotMatch(shareHtml, /lucide\.min\.js/, 'share.html should use inline SVG icons without external script race');
});
