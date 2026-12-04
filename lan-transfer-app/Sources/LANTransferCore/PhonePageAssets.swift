import Foundation

enum PhonePageAssets {
    static func renderHTML(payloadJSON: String) -> String {
        """
        <!doctype html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
          <meta name="theme-color" content="#F4F6FA" media="(prefers-color-scheme: light)">
          <meta name="theme-color" content="#0B0F17" media="(prefers-color-scheme: dark)">
          <link rel="icon" type="image/svg+xml" href="data:image/svg+xml,%3Csvg%20xmlns=%22http://www.w3.org/2000/svg%22%20viewBox=%220%200%2032%2032%22%3E%3Cdefs%3E%3ClinearGradient%20id=%22ab-bg%22%20x1=%2210%25%22%20y1=%2292%25%22%20x2=%2290%25%22%20y2=%228%25%22%3E%3Cstop%20offset=%220%25%22%20stop-color=%22%231E3A8A%22/%3E%3Cstop%20offset=%2256%25%22%20stop-color=%22%230B6BCB%22/%3E%3Cstop%20offset=%22100%25%22%20stop-color=%22%2306B6D4%22/%3E%3C/linearGradient%3E%3ClinearGradient%20id=%22ab-rim%22%20x1=%2250%25%22%20y1=%220%25%22%20x2=%2250%25%22%20y2=%22100%25%22%3E%3Cstop%20offset=%220%25%22%20stop-color=%22%23FFFFFF%22%20stop-opacity=%220.52%22/%3E%3Cstop%20offset=%22100%25%22%20stop-color=%22%23071430%22%20stop-opacity=%220.25%22/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect%20x=%221%22%20y=%221%22%20width=%2230%22%20height=%2230%22%20rx=%228.5%22%20fill=%22url(%23ab-bg)%22/%3E%3Crect%20x=%221.5%22%20y=%221.5%22%20width=%2229%22%20height=%2229%22%20rx=%228%22%20fill=%22none%22%20stroke=%22url(%23ab-rim)%22%20stroke-width=%220.8%22/%3E%3Cg%20fill=%22none%22%20stroke-linecap=%22round%22%20stroke-linejoin=%22round%22%3E%3Cpath%20d=%22M7.6%2016.8C7.6%2011.7%2011.2%209.4%2016.2%209.4H23%22%20stroke=%22%23FFFFFF%22%20stroke-width=%222.65%22/%3E%3Cpath%20d=%22M19.7%206L23.8%209.4L19.7%2012.8%22%20stroke=%22%23FFFFFF%22%20stroke-width=%222.65%22/%3E%3Cpath%20d=%22M24.4%2015.2C24.4%2020.3%2020.8%2022.6%2015.8%2022.6H9%22%20stroke=%22%23B6ECFF%22%20stroke-width=%222.65%22/%3E%3Cpath%20d=%22M12.3%2026L8.2%2022.6L12.3%2019.2%22%20stroke=%22%23B6ECFF%22%20stroke-width=%222.65%22/%3E%3C/g%3E%3Ccircle%20cx=%2216%22%20cy=%2216%22%20r=%222.1%22%20fill=%22%23FFFFFF%22/%3E%3C/svg%3E">
          <title>LAN Transfer</title>
          <style>
        \(css)
          </style>
        </head>
        <body>
          <header class="site-header">
            <div class="header-inner">
              <div class="brand">
                <div class="brand-mark" id="brandMark" aria-hidden="true">
                  <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="100%" height="100%" aria-hidden="true">
                    <defs>
                      <linearGradient id="airbeam-bg" x1="10%" y1="92%" x2="90%" y2="8%">
                        <stop offset="0%" stop-color="#1E3A8A"/>
                        <stop offset="56%" stop-color="#0B6BCB"/>
                        <stop offset="100%" stop-color="#06B6D4"/>
                      </linearGradient>
                      <linearGradient id="airbeam-rim" x1="50%" y1="0%" x2="50%" y2="100%">
                        <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.52"/>
                        <stop offset="100%" stop-color="#071430" stop-opacity="0.25"/>
                      </linearGradient>
                    </defs>
                    <rect x="1" y="1" width="30" height="30" rx="8.5" fill="url(#airbeam-bg)"/>
                    <rect x="1.5" y="1.5" width="29" height="29" rx="8" fill="none" stroke="url(#airbeam-rim)" stroke-width="0.8"/>
                    <g fill="none" stroke-linecap="round" stroke-linejoin="round">
                      <path d="M7.6 16.8C7.6 11.7 11.2 9.4 16.2 9.4H23" stroke="#FFFFFF" stroke-width="2.65"/>
                      <path d="M19.7 6L23.8 9.4L19.7 12.8" stroke="#FFFFFF" stroke-width="2.65"/>
                      <path d="M24.4 15.2C24.4 20.3 20.8 22.6 15.8 22.6H9" stroke="#B6ECFF" stroke-width="2.65"/>
                      <path d="M12.3 26L8.2 22.6L12.3 19.2" stroke="#B6ECFF" stroke-width="2.65"/>
                    </g>
                    <circle cx="16" cy="16" r="2.1" fill="#FFFFFF"/>
                  </svg>
                </div>
                <span class="brand-title" data-i18n="brand">LAN Transfer</span>
              </div>
              <div class="header-controls">
                <button type="button" class="icon-btn refresh-btn" id="refreshBtn" aria-label="Refresh">
                  <span class="btn-icon" id="refreshIcon" aria-hidden="true"></span>
                </button>
                <div class="lang-switch" id="langSwitch" role="group" aria-label="Language">
                  <button type="button" class="lang-btn" data-lang="en">EN</button>
                  <button type="button" class="lang-btn" data-lang="zh">中文</button>
                </div>
              </div>
            </div>
          </header>

          <main class="page">
            <section class="hero">
              <div class="hero-top">
                <span class="status-pill">
                  <span class="status-dot" aria-hidden="true"></span>
                  <span id="connectionBadge">Direct on LAN</span>
                </span>
              </div>
              <div class="hero-row">
                <div class="hero-copy">
                  <h1 id="heroTitle">Ready on your phone</h1>
                  <p class="hero-subtitle" id="heroSubtitle">Tap text to copy or download files over Wi-Fi.</p>
                </div>
                <div class="hero-actions" id="heroActions" hidden>
                  <button type="button" class="batch-btn" id="copyAllBtn" hidden>
                    <span class="btn-icon" id="copyAllIcon" aria-hidden="true"></span>
                    <span id="copyAllLabel">Copy all</span>
                  </button>
                  <button type="button" class="batch-btn primary" id="downloadAllBtn" hidden>
                    <span class="btn-icon" id="downloadAllIcon" aria-hidden="true"></span>
                    <span id="downloadAllLabel">Download all</span>
                  </button>
                </div>
              </div>
            </section>

            <div class="error-banner" id="errorBanner" role="alert" hidden>
              <div class="error-body">
                <span class="error-icon" id="errorIcon" aria-hidden="true"></span>
                <span class="error-text" id="errorText"></span>
              </div>
              <button type="button" class="secondary-btn retry-btn" id="retryBtn"></button>
            </div>

            <div class="controls-bar" id="controlsBar" hidden>
              <nav class="segmented-control" id="filterBar" aria-label="Filter content" hidden>
                <button type="button" class="seg-btn" data-filter="all" id="filterAll"></button>
                <button type="button" class="seg-btn" data-filter="text" id="filterText"></button>
                <button type="button" class="seg-btn" data-filter="files" id="filterFiles"></button>
              </nav>
              <div class="search-wrap" id="searchWrap" hidden>
                <span class="search-icon" id="searchIcon" aria-hidden="true"></span>
                <input type="search" class="search-input" id="searchInput" autocomplete="off" spellcheck="false">
                <button type="button" class="search-clear" id="searchClear" aria-label="Clear search" hidden>
                  <span class="btn-icon" id="searchClearIcon" aria-hidden="true"></span>
                </button>
              </div>
            </div>

            <section class="card skeleton-card" id="loadingCard" aria-hidden="true" hidden>
              <div class="skeleton-row">
                <div class="skeleton-box"></div>
                <div class="skeleton-lines">
                  <div class="skeleton-line wide"></div>
                  <div class="skeleton-line narrow"></div>
                </div>
              </div>
              <div class="skeleton-row">
                <div class="skeleton-box"></div>
                <div class="skeleton-lines">
                  <div class="skeleton-line wide"></div>
                  <div class="skeleton-line narrow"></div>
                </div>
              </div>
            </section>

            <section class="card empty-card" id="emptyCard" hidden>
              <div class="empty-icon" id="emptyIcon" aria-hidden="true"></div>
              <h2 class="empty-title" id="emptyTitle"></h2>
              <p class="empty-hint" id="emptyHint"></p>
              <button type="button" class="secondary-btn empty-refresh" id="emptyRefreshBtn">
                <span class="btn-icon" id="emptyRefreshIcon" aria-hidden="true"></span>
                <span id="emptyRefreshLabel"></span>
              </button>
            </section>

            <section class="card empty-card" id="noMatchesCard" hidden>
              <div class="empty-icon" id="noMatchesIcon" aria-hidden="true"></div>
              <h2 class="empty-title" id="noMatchesTitle"></h2>
              <p class="empty-hint" id="noMatchesHint"></p>
              <button type="button" class="secondary-btn" id="clearSearchBtn"></button>
            </section>

            <section class="card" id="textCard" hidden>
              <div class="card-header">
                <div class="card-heading">
                  <h2 id="textTitle">Shared text</h2>
                  <p class="card-summary" id="textSummary"></p>
                </div>
                <span class="tap-hint" id="tapCopyHint"></span>
              </div>
              <div class="item-list" id="textList" role="list"></div>
            </section>

            <section class="card" id="fileCard" hidden>
              <div class="card-header">
                <div class="card-heading">
                  <h2 id="fileTitle">Shared files</h2>
                  <p class="card-summary" id="fileSummary"></p>
                </div>
              </div>
              <div class="item-list" id="fileList" role="list"></div>
            </section>

            <footer class="footer">
              <p id="privacyNote"></p>
            </footer>
          </main>

          <div class="lightbox" id="lightbox" role="dialog" aria-modal="true" aria-labelledby="lightboxName" hidden>
            <div class="lightbox-backdrop" id="lightboxBackdrop"></div>
            <div class="lightbox-panel">
              <div class="lightbox-topbar">
                <div class="lightbox-meta">
                  <div class="lightbox-name" id="lightboxName"></div>
                  <div class="lightbox-size" id="lightboxSize"></div>
                </div>
                <div class="lightbox-actions">
                  <a class="batch-btn primary" id="lightboxDownload" download>
                    <span class="btn-icon" id="lightboxDownloadIcon" aria-hidden="true"></span>
                    <span id="lightboxDownloadLabel">Download</span>
                  </a>
                  <button type="button" class="icon-btn lightbox-close" id="lightboxClose" aria-label="Close">
                    <span class="btn-icon" id="lightboxCloseIcon" aria-hidden="true"></span>
                  </button>
                </div>
              </div>
              <div class="lightbox-stage">
                <img id="lightboxImg" alt="">
              </div>
            </div>
          </div>

          <div class="toast" id="toast" role="status" aria-live="polite" hidden></div>
          <script id="shared-data" type="application/json">\(payloadJSON)</script>
          <script>
        \(javascript)
          </script>
        </body>
        </html>
        """
    }

    private static let css = #"""
    :root {
      color-scheme: light dark;
      --canvas: #F4F6FA;
      --surface: #FFFFFF;
      --surface-elevated: #EEF2F7;
      --header-bg: rgba(255, 255, 255, 0.82);
      --border: #E2E8F0;
      --divider: #EDF1F7;
      --ink: #0F172A;
      --ink-secondary: #475569;
      --ink-tertiary: #64748B;
      --accent: #0B6BCB;
      --accent-hover: #0954A5;
      --on-accent: #FFFFFF;
      --accent-soft: #E0F2FE;
      --accent-on-soft: #075985;
      --signal: #10B981;
      --signal-ink: #047857;
      --signal-soft: #ECFDF5;
      --warning: #D97706;
      --warning-soft: #FFFBEB;
      --warning-on-soft: #B45309;
      --danger: #DC2626;
      --on-danger: #FFFFFF;
      --danger-soft: #FEF2F2;
      --danger-border: #FECACA;
      --toast-bg: #0F172A;
      --toast-ink: #FFFFFF;
      --card-shadow: 0 1px 2px rgba(15, 23, 42, 0.04), 0 8px 24px rgba(15, 23, 42, 0.05);
      --cat-image-bg: #F3E8FF;
      --cat-image-fg: #7C3AED;
      --cat-video-bg: #FFE4E6;
      --cat-video-fg: #E11D48;
      --cat-audio-bg: #FEF3C7;
      --cat-audio-fg: #B45309;
      --cat-archive-bg: #CCFBF1;
      --cat-archive-fg: #0F766E;
      --cat-document-bg: #E0F2FE;
      --cat-document-fg: #0369A1;
      --cat-default-bg: #F1F5F9;
      --cat-default-fg: #47554C;
      --radius-card: 14px;
      --radius-control: 10px;
      --radius-pill: 999px;
      --ease: 160ms cubic-bezier(0.2, 0, 0, 1);
    }

    @media (prefers-color-scheme: dark) {
      :root {
        --canvas: #0B0F17;
        --surface: #131924;
        --surface-elevated: #1B2332;
        --header-bg: rgba(19, 25, 36, 0.82);
        --border: #263245;
        --divider: #1E293B;
        --ink: #F1F5F9;
        --ink-secondary: #94A3B8;
        --ink-tertiary: #64748B;
        --accent: #38BDF8;
        --accent-hover: #7DD3FC;
        --on-accent: #061B2B;
        --accent-soft: rgba(56, 189, 248, 0.15);
        --accent-on-soft: #7DD3FC;
        --signal: #34D399;
        --signal-ink: #6EE7B7;
        --signal-soft: rgba(52, 211, 153, 0.15);
        --warning: #FBBF24;
        --warning-soft: rgba(251, 191, 36, 0.14);
        --warning-on-soft: #FDE68A;
        --danger: #F87171;
        --on-danger: #2A0808;
        --danger-soft: rgba(248, 113, 113, 0.15);
        --danger-border: rgba(248, 113, 113, 0.30);
        --toast-bg: #1E293B;
        --toast-ink: #F1F5F9;
        --card-shadow: none;
        --cat-image-bg: rgba(167, 139, 250, 0.16);
        --cat-image-fg: #C4B5FD;
        --cat-video-bg: rgba(251, 113, 133, 0.16);
        --cat-video-fg: #FDA4AF;
        --cat-audio-bg: rgba(251, 191, 36, 0.16);
        --cat-audio-fg: #FCD34D;
        --cat-archive-bg: rgba(45, 212, 191, 0.16);
        --cat-archive-fg: #5EEAD4;
        --cat-document-bg: rgba(56, 189, 248, 0.16);
        --cat-document-fg: #7DD3FC;
        --cat-default-bg: rgba(148, 163, 184, 0.16);
        --cat-default-fg: #CBD5E1;
      }
    }

    [hidden] {
      display: none !important;
    }

    *, *::before, *::after {
      box-sizing: border-box;
    }

    html {
      -webkit-text-size-adjust: 100%;
    }

    body {
      margin: 0;
      min-height: 100vh;
      min-width: 320px;
      background:
        radial-gradient(circle at 12% 0%, rgba(11, 107, 203, 0.08), transparent 44%),
        radial-gradient(circle at 92% 8%, rgba(6, 182, 212, 0.07), transparent 36%),
        var(--canvas);
      color: var(--ink);
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", "PingFang SC", "Hiragino Sans GB", sans-serif;
      font-size: 15px;
      line-height: 1.5;
      overflow-x: hidden;
    }

    @media (prefers-color-scheme: dark) {
      body {
        background:
          radial-gradient(circle at 12% 0%, rgba(56, 189, 248, 0.10), transparent 42%),
          radial-gradient(circle at 92% 8%, rgba(6, 182, 212, 0.07), transparent 34%),
          var(--canvas);
      }
    }

    button, a, input {
      font: inherit;
      color: inherit;
      -webkit-tap-highlight-color: transparent;
    }

    button {
      cursor: pointer;
    }

    button:focus-visible, a:focus-visible, input:focus-visible {
      outline: 2px solid var(--accent);
      outline-offset: 2px;
    }

    .site-header {
      position: sticky;
      top: 0;
      z-index: 20;
      padding-top: env(safe-area-inset-top);
      padding-left: env(safe-area-inset-left);
      padding-right: env(safe-area-inset-right);
      background: var(--header-bg);
      backdrop-filter: blur(16px);
      -webkit-backdrop-filter: blur(16px);
      border-bottom: 1px solid var(--border);
    }

    .header-inner, .page {
      width: min(100% - 32px, 780px);
      margin: 0 auto;
    }

    .header-inner {
      min-height: 58px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 7px 0;
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 10px;
      min-width: 0;
    }

    .brand-mark {
      width: 32px;
      height: 32px;
      flex: 0 0 32px;
      display: grid;
      place-items: center;
      filter: drop-shadow(0 2px 5px rgba(11, 107, 203, 0.22));
    }

    .brand-title {
      font-size: 16px;
      font-weight: 700;
      letter-spacing: -0.015em;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .header-controls {
      display: flex;
      align-items: center;
      gap: 8px;
      flex-shrink: 0;
    }

    .lang-switch {
      display: inline-flex;
      align-items: center;
      padding: 2px;
      border: 1px solid var(--border);
      border-radius: var(--radius-pill);
      background: var(--surface-elevated);
    }

    .lang-btn {
      min-width: 44px;
      min-height: 40px;
      padding: 0 12px;
      border: 0;
      border-radius: var(--radius-pill);
      background: transparent;
      color: var(--ink-secondary);
      font-size: 13px;
      font-weight: 600;
      transition: background-color var(--ease), color var(--ease);
    }

    .lang-btn.active {
      background: var(--surface);
      color: var(--accent-on-soft);
      box-shadow: 0 1px 2px rgba(15, 23, 42, 0.08);
    }

    .page {
      padding: 20px 0 calc(34px + env(safe-area-inset-bottom));
      padding-left: env(safe-area-inset-left);
      padding-right: env(safe-area-inset-right);
    }

    .hero {
      margin-bottom: 16px;
    }

    .hero-top {
      margin-bottom: 8px;
    }

    .status-pill {
      display: inline-flex;
      align-items: center;
      gap: 7px;
      padding: 4px 11px;
      border-radius: var(--radius-pill);
      background: var(--signal-soft);
      color: var(--signal-ink);
      font-size: 12.5px;
      font-weight: 600;
      max-width: 100%;
    }

    .status-dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--signal);
      flex-shrink: 0;
      box-shadow: 0 0 0 3px rgba(16, 185, 129, 0.20);
    }

    .hero-row {
      display: flex;
      flex-wrap: wrap;
      align-items: flex-end;
      justify-content: space-between;
      gap: 12px 16px;
    }

    .hero-copy {
      min-width: 0;
      flex: 1 1 260px;
    }

    .hero h1 {
      margin: 0;
      font-size: clamp(24px, 5vw, 30px);
      font-weight: 700;
      line-height: 1.18;
      letter-spacing: -0.025em;
    }

    .hero-subtitle {
      margin: 5px 0 0;
      color: var(--ink-secondary);
      font-size: 14px;
      line-height: 1.45;
    }

    .hero-actions {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
      flex-shrink: 0;
    }

    .batch-btn, .secondary-btn {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 7px;
      min-height: 44px;
      padding: 0 15px;
      border-radius: var(--radius-control);
      font-size: 13.5px;
      font-weight: 600;
      white-space: nowrap;
      text-decoration: none;
      flex-shrink: 0;
      transition: background-color var(--ease), border-color var(--ease), color var(--ease), transform var(--ease);
    }

    .batch-btn {
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--ink);
    }

    .batch-btn:hover {
      background: var(--surface-elevated);
      border-color: var(--accent);
    }

    .batch-btn.primary {
      border: 0;
      background: var(--accent);
      color: var(--on-accent);
    }

    .batch-btn.primary:hover {
      background: var(--accent-hover);
    }

    .secondary-btn {
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--ink);
    }

    .secondary-btn:hover {
      background: var(--surface-elevated);
    }

    .controls-bar {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 10px;
      margin-bottom: 16px;
    }

    .segmented-control {
      display: inline-flex;
      align-items: center;
      padding: 3px;
      border: 1px solid var(--border);
      border-radius: var(--radius-pill);
      background: var(--surface-elevated);
      gap: 2px;
      max-width: 100%;
    }

    .seg-btn {
      min-height: 40px;
      padding: 0 14px;
      border: 0;
      border-radius: var(--radius-pill);
      background: transparent;
      color: var(--ink-secondary);
      font-size: 13.5px;
      font-weight: 600;
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
      transition: background-color var(--ease), color var(--ease), box-shadow var(--ease);
    }

    .seg-btn.active {
      background: var(--accent);
      color: var(--on-accent);
      box-shadow: 0 1px 3px rgba(15, 23, 42, 0.12);
    }

    .search-wrap {
      position: relative;
      display: flex;
      align-items: center;
      flex: 1 1 200px;
      min-width: 0;
    }

    .search-icon {
      position: absolute;
      left: 13px;
      color: var(--ink-tertiary);
      display: inline-flex;
      pointer-events: none;
    }

    .search-input {
      width: 100%;
      min-height: 44px;
      padding: 0 48px 0 38px;
      border: 1px solid var(--border);
      border-radius: var(--radius-pill);
      background: var(--surface);
      color: var(--ink);
      font-size: 14px;
    }

    .search-input::placeholder {
      color: var(--ink-tertiary);
    }

    .search-clear {
      position: absolute;
      right: 2px;
      width: 44px;
      min-width: 44px;
      height: 44px;
      min-height: 44px;
      border: 0;
      border-radius: 50%;
      background: transparent;
      color: var(--ink-secondary);
      display: inline-grid;
      place-items: center;
    }

    .error-banner {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      margin-bottom: 16px;
      padding: 12px 14px;
      border: 1px solid var(--danger-border);
      border-radius: var(--radius-card);
      background: var(--danger-soft);
      color: var(--danger);
    }

    .error-body {
      display: flex;
      align-items: center;
      gap: 10px;
      min-width: 0;
      font-size: 13.5px;
      font-weight: 500;
    }

    .error-icon {
      display: inline-flex;
      flex-shrink: 0;
    }

    .card {
      margin-bottom: 16px;
      border: 1px solid var(--border);
      border-radius: var(--radius-card);
      background: var(--surface);
      box-shadow: var(--card-shadow);
      overflow: hidden;
    }

    .card-header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 14px 18px;
      border-bottom: 1px solid var(--divider);
    }

    .card-heading {
      min-width: 0;
    }

    .card-heading h2 {
      margin: 0;
      font-size: 15.5px;
      font-weight: 650;
      line-height: 1.3;
    }

    .card-summary {
      margin: 2px 0 0;
      color: var(--ink-secondary);
      font-size: 12.5px;
      font-variant-numeric: tabular-nums;
    }

    .tap-hint {
      font-size: 12px;
      font-weight: 500;
      color: var(--ink-tertiary);
      white-space: nowrap;
    }

    .icon-btn {
      width: 44px;
      height: 44px;
      min-width: 44px;
      min-height: 44px;
      display: inline-grid;
      place-items: center;
      border: 1px solid var(--border);
      border-radius: var(--radius-control);
      background: var(--surface-elevated);
      color: var(--ink);
      text-decoration: none;
      flex-shrink: 0;
      transition: background-color var(--ease), border-color var(--ease), color var(--ease), transform var(--ease);
    }

    .icon-btn:hover {
      background: var(--accent-soft);
      border-color: var(--accent);
      color: var(--accent-on-soft);
    }

    .icon-btn.is-copied {
      background: var(--signal-soft);
      border-color: var(--signal);
      color: var(--signal-ink);
    }

    .btn-icon {
      display: inline-flex;
      align-items: center;
      justify-content: center;
    }

    .is-spinning svg {
      animation: spin 700ms linear infinite;
    }

    @keyframes spin {
      from { transform: rotate(0deg); }
      to { transform: rotate(360deg); }
    }

    .item-list {
      display: flex;
      flex-direction: column;
    }

    .item-row {
      display: grid;
      grid-template-columns: minmax(0, 1fr) 44px;
      gap: 12px;
      align-items: start;
      padding: 14px 18px;
      border-bottom: 1px solid var(--divider);
      transition: background-color var(--ease);
    }

    .item-row:last-child {
      border-bottom: 0;
    }

    .item-row.text-row {
      cursor: pointer;
    }

    .item-row.text-row:hover {
      background: var(--surface-elevated);
    }

    .item-row.text-row.just-copied {
      background: var(--signal-soft);
    }

    .item-row.is-pinned {
      background: color-mix(in srgb, var(--accent-soft) 36%, transparent);
    }

    .pin-badge {
      display: inline-flex;
      align-items: center;
      padding: 1px 6px;
      border-radius: 999px;
      font-size: 10.5px;
      font-weight: 650;
      color: var(--accent-on-soft);
      background: var(--accent-soft);
      vertical-align: middle;
    }

    .item-row.file-row {
      grid-template-columns: 48px minmax(0, 1fr) 44px;
      align-items: center;
    }

    .item-content {
      min-width: 0;
    }

    .text-body {
      margin: 0;
      font-size: 15px;
      line-height: 1.55;
      white-space: pre-wrap;
      overflow-wrap: anywhere;
      user-select: text;
      -webkit-user-select: text;
    }

    .text-body.is-clamped {
      display: -webkit-box;
      -webkit-box-orient: vertical;
      -webkit-line-clamp: 4;
      overflow: hidden;
    }

    .url-chips {
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
      margin-top: 8px;
    }

    .url-chip {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      min-height: 36px;
      max-width: 100%;
      padding: 0 11px;
      border: 1px solid var(--border);
      border-radius: var(--radius-pill);
      background: var(--accent-soft);
      color: var(--accent-on-soft);
      font-size: 12.5px;
      font-weight: 600;
      text-decoration: none;
      transition: background-color var(--ease), border-color var(--ease);
    }

    .url-chip:hover {
      border-color: var(--accent);
    }

    .url-chip-label {
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
      max-width: 240px;
    }

    .expand-btn {
      display: inline-flex;
      align-items: center;
      gap: 5px;
      min-height: 44px;
      margin-top: 2px;
      padding: 0 2px;
      border: 0;
      background: transparent;
      color: var(--accent-on-soft);
      font-size: 13px;
      font-weight: 600;
    }

    .item-meta {
      margin-top: 6px;
      color: var(--ink-tertiary);
      font-size: 12.5px;
      font-variant-numeric: tabular-nums;
      display: flex;
      align-items: center;
      flex-wrap: wrap;
      gap: 4px 8px;
    }

    .file-tile {
      width: 48px;
      height: 48px;
      border-radius: 11px;
      display: grid;
      place-items: center;
      background: var(--cat-default-bg);
      color: var(--cat-default-fg);
      flex-shrink: 0;
      overflow: hidden;
    }

    .file-tile[data-category="image"] { background: var(--cat-image-bg); color: var(--cat-image-fg); }
    .file-tile[data-category="video"] { background: var(--cat-video-bg); color: var(--cat-video-fg); }
    .file-tile[data-category="audio"] { background: var(--cat-audio-bg); color: var(--cat-audio-fg); }
    .file-tile[data-category="archive"] { background: var(--cat-archive-bg); color: var(--cat-archive-fg); }
    .file-tile[data-category="document"] { background: var(--cat-document-bg); color: var(--cat-document-fg); }

    .thumb-btn {
      width: 48px;
      height: 48px;
      padding: 0;
      border: 1px solid var(--border);
      border-radius: 11px;
      background: var(--surface-elevated);
      overflow: hidden;
      display: block;
      flex-shrink: 0;
      transition: transform var(--ease), border-color var(--ease);
    }

    .thumb-btn:hover {
      border-color: var(--accent);
      transform: scale(1.03);
    }

    .thumb-img {
      width: 100%;
      height: 100%;
      object-fit: cover;
      display: block;
    }

    .file-name {
      margin: 0;
      font-size: 15px;
      font-weight: 600;
      line-height: 1.35;
      display: -webkit-box;
      -webkit-box-orient: vertical;
      -webkit-line-clamp: 2;
      overflow: hidden;
      overflow-wrap: anywhere;
    }

    .empty-card {
      padding: 36px 22px;
      text-align: center;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 10px;
    }

    .empty-icon {
      width: 54px;
      height: 54px;
      border-radius: 15px;
      display: grid;
      place-items: center;
      background: var(--accent-soft);
      color: var(--accent-on-soft);
    }

    .empty-title {
      margin: 2px 0 0;
      font-size: 17px;
      font-weight: 650;
    }

    .empty-hint {
      margin: 0 0 6px;
      max-width: 340px;
      color: var(--ink-secondary);
      font-size: 14px;
    }

    .skeleton-card {
      padding: 16px 18px;
      display: flex;
      flex-direction: column;
      gap: 16px;
    }

    .skeleton-row {
      display: flex;
      align-items: center;
      gap: 12px;
    }

    .skeleton-box, .skeleton-line {
      background: linear-gradient(90deg, var(--surface-elevated) 25%, var(--divider) 50%, var(--surface-elevated) 75%);
      background-size: 200% 100%;
      animation: shimmer 1.2s ease-in-out infinite;
    }

    .skeleton-box {
      width: 48px;
      height: 48px;
      border-radius: 11px;
      flex-shrink: 0;
    }

    .skeleton-lines {
      flex: 1;
      display: flex;
      flex-direction: column;
      gap: 8px;
    }

    .skeleton-line {
      height: 12px;
      border-radius: 6px;
    }

    .skeleton-line.wide { width: 72%; }
    .skeleton-line.narrow { width: 42%; }

    @keyframes shimmer {
      0% { background-position: 200% 0; }
      100% { background-position: -200% 0; }
    }

    .footer {
      margin-top: 18px;
      text-align: center;
      color: var(--ink-tertiary);
      font-size: 12.5px;
      line-height: 1.5;
    }

    .footer p {
      margin: 0;
    }

    .lightbox {
      position: fixed;
      inset: 0;
      z-index: 60;
      display: grid;
      place-items: center;
      padding: calc(16px + env(safe-area-inset-top)) calc(16px + env(safe-area-inset-right)) calc(16px + env(safe-area-inset-bottom)) calc(16px + env(safe-area-inset-left));
    }

    .lightbox-backdrop {
      position: absolute;
      inset: 0;
      background: rgba(8, 12, 20, 0.84);
      backdrop-filter: blur(14px);
      -webkit-backdrop-filter: blur(14px);
    }

    .lightbox-panel {
      position: relative;
      z-index: 1;
      width: min(100%, 880px);
      max-height: 90vh;
      display: flex;
      flex-direction: column;
      border-radius: 16px;
      border: 1px solid rgba(255, 255, 255, 0.14);
      background: #0F172A;
      color: #F1F5F9;
      overflow: hidden;
      box-shadow: 0 24px 64px rgba(0, 0, 0, 0.45);
    }

    .lightbox-topbar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 12px 14px;
      border-bottom: 1px solid rgba(255, 255, 255, 0.10);
    }

    .lightbox-meta {
      min-width: 0;
    }

    .lightbox-name {
      font-size: 14px;
      font-weight: 650;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .lightbox-size {
      font-size: 12px;
      color: #94A3B8;
      font-variant-numeric: tabular-nums;
    }

    .lightbox-actions {
      display: flex;
      align-items: center;
      gap: 8px;
      flex-shrink: 0;
    }

    .lightbox-close {
      background: rgba(255, 255, 255, 0.10);
      border-color: rgba(255, 255, 255, 0.16);
      color: #F1F5F9;
    }

    .lightbox-stage {
      flex: 1;
      min-height: 220px;
      display: grid;
      place-items: center;
      padding: 16px;
      overflow: auto;
      background: rgba(0, 0, 0, 0.35);
    }

    .lightbox-stage img {
      max-width: 100%;
      max-height: 72vh;
      object-fit: contain;
      border-radius: 8px;
    }

    .toast {
      position: fixed;
      left: max(16px, env(safe-area-inset-left));
      right: max(16px, env(safe-area-inset-right));
      bottom: calc(20px + env(safe-area-inset-bottom));
      max-width: 400px;
      margin: 0 auto;
      padding: 12px 16px;
      border-radius: 12px;
      background: var(--toast-bg);
      color: var(--toast-ink);
      font-size: 13.5px;
      font-weight: 500;
      text-align: center;
      box-shadow: 0 12px 32px rgba(0, 0, 0, 0.28);
      z-index: 70;
    }

    @media (max-width: 560px) {
      .header-inner, .page {
        width: min(100% - 24px, 780px);
      }

      .lang-btn, .seg-btn, .url-chip, .search-clear {
        min-height: 44px;
      }

      .lang-btn {
        min-width: 44px;
      }

      .page {
        padding-top: 16px;
      }

      .card-header {
        padding: 13px 14px;
      }

      .item-row {
        padding: 13px 14px;
      }

      .tap-hint {
        display: none;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      *, *::before, *::after {
        animation-duration: 0.01ms !important;
        animation-iteration-count: 1 !important;
        transition-duration: 0.01ms !important;
      }
    }
    """#

    private static let javascript = #"""
    (() => {
      const SVG_NS = 'http://www.w3.org/2000/svg';
      const SAFE_IMAGE_MIMES = new Set(['image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/avif']);

      const ICONS = {
        brand: [
          ['path', { d: 'M5 10.5 10.5 5l5.5 5.5' }],
          ['path', { d: 'M10.5 5v9.5' }],
          ['path', { d: 'M19 13.5 13.5 19 8 13.5' }],
          ['path', { d: 'M13.5 19V9.5' }]
        ],
        refresh: [
          ['path', { d: 'M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8' }],
          ['path', { d: 'M21 3v5h-5' }],
          ['path', { d: 'M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16' }],
          ['path', { d: 'M8 16H3v5' }]
        ],
        copy: [
          ['rect', { width: '14', height: '14', x: '8', y: '8', rx: '2', ry: '2' }],
          ['path', { d: 'M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2' }]
        ],
        check: [
          ['path', { d: 'M20 6 9 17l-5-5' }]
        ],
        download: [
          ['path', { d: 'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4' }],
          ['polyline', { points: '7 10 12 15 17 10' }],
          ['line', { x1: '12', x2: '12', y1: '15', y2: '3' }]
        ],
        search: [
          ['circle', { cx: '11', cy: '11', r: '8' }],
          ['path', { d: 'm21 21-4.3-4.3' }]
        ],
        close: [
          ['path', { d: 'M18 6 6 18' }],
          ['path', { d: 'm6 6 12 12' }]
        ],
        externalLink: [
          ['path', { d: 'M15 3h6v6' }],
          ['path', { d: 'M10 14 21 3' }],
          ['path', { d: 'M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6' }]
        ],
        chevronDown: [
          ['path', { d: 'm6 9 6 6 6-6' }]
        ],
        chevronUp: [
          ['path', { d: 'm18 15-6-6-6 6' }]
        ],
        inbox: [
          ['polyline', { points: '22 12 16 12 14 15 10 15 8 12 2 12' }],
          ['path', { d: 'M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z' }]
        ],
        alert: [
          ['circle', { cx: '12', cy: '12', r: '10' }],
          ['line', { x1: '12', x2: '12', y1: '8', y2: '12' }],
          ['line', { x1: '12', x2: '12.01', y1: '16', y2: '16' }]
        ],
        image: [
          ['rect', { width: '18', height: '18', x: '3', y: '3', rx: '2', ry: '2' }],
          ['circle', { cx: '9', cy: '9', r: '2' }],
          ['path', { d: 'm21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21' }]
        ],
        video: [
          ['rect', { width: '18', height: '18', x: '3', y: '3', rx: '2' }],
          ['path', { d: 'M7 3v18' }],
          ['path', { d: 'M17 3v18' }],
          ['path', { d: 'M3 7.5h4' }],
          ['path', { d: 'M3 12h18' }],
          ['path', { d: 'M3 16.5h4' }],
          ['path', { d: 'M17 7.5h4' }],
          ['path', { d: 'M17 16.5h4' }]
        ],
        audio: [
          ['path', { d: 'M9 18V5l12-2v13' }],
          ['circle', { cx: '6', cy: '18', r: '3' }],
          ['circle', { cx: '18', cy: '16', r: '3' }]
        ],
        archive: [
          ['rect', { width: '20', height: '5', x: '2', y: '3', rx: '1' }],
          ['path', { d: 'M4 8v11a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8' }],
          ['path', { d: 'M10 12h4' }]
        ],
        document: [
          ['path', { d: 'M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z' }],
          ['path', { d: 'M14 2v4a2 2 0 0 0 2 2h4' }],
          ['path', { d: 'M10 9H8' }],
          ['path', { d: 'M16 13H8' }],
          ['path', { d: 'M16 17H8' }]
        ],
        default: [
          ['path', { d: 'M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z' }],
          ['path', { d: 'M14 2v4a2 2 0 0 0 2 2h4' }]
        ]
      };

      function createIcon(name, size = 18) {
        const svg = document.createElementNS(SVG_NS, 'svg');
        svg.setAttribute('viewBox', '0 0 24 24');
        svg.setAttribute('width', String(size));
        svg.setAttribute('height', String(size));
        svg.setAttribute('fill', 'none');
        svg.setAttribute('stroke', 'currentColor');
        svg.setAttribute('stroke-width', name === 'brand' ? '2.1' : '1.8');
        svg.setAttribute('stroke-linecap', 'round');
        svg.setAttribute('stroke-linejoin', 'round');
        svg.setAttribute('aria-hidden', 'true');
        const shapes = ICONS[name] || ICONS.default;
        for (const [tag, attrs] of shapes) {
          const el = document.createElementNS(SVG_NS, tag);
          for (const [k, v] of Object.entries(attrs)) {
            el.setAttribute(k, v);
          }
          svg.appendChild(el);
        }
        return svg;
      }

      const COPY = {
        en: {
          brand: 'LAN Transfer',
          direct: 'Direct on LAN',
          ready: 'Ready on your phone',
          subtitle: 'Tap text to copy or download files over Wi-Fi.',
          filterAll: 'All',
          filterText: 'Text',
          filterFiles: 'Files',
          searchPlaceholder: 'Search files & text...',
          clearSearch: 'Clear search',
          noMatchesTitle: 'No matching items',
          noMatchesHint: 'Try a different keyword or clear the search filter.',
          sharedText: 'Shared text',
          sharedFiles: 'Shared files',
          tapToCopy: 'Tap row to copy',
          copyAll: 'Copy all',
          downloadAll: 'Download all',
          copy: 'Copy',
          download: 'Download',
          previewImage: 'Preview image',
          close: 'Close',
          refresh: 'Refresh',
          retry: 'Retry',
          showMore: 'Show more',
          showLess: 'Show less',
          itemsOne: '1 item',
          itemsMany: '{n} items',
          filesOne: '1 file',
          filesMany: '{n} files',
          chars: 'chars',
          pinned: 'Pinned',
          emptyTitle: 'Nothing shared yet',
          emptyHint: 'Drop files or paste text on your Mac, then tap Refresh.',
          privacy: 'Only people on this local network with this link can view its contents.',
          copied: 'Copied to clipboard',
          copyFailed: 'Copy failed. Select the text and copy manually.',
          multipleDownloads: 'Your browser may ask to allow multiple downloads.',
          refreshed: 'Updated from Mac',
          refreshFailed: 'Could not refresh. Check that your Mac and phone are on the same Wi-Fi.'
        },
        zh: {
          brand: '邻传',
          direct: '局域网直连',
          ready: '内容已准备好',
          subtitle: '轻触文本即可复制，点击图片预览或下载文件。',
          filterAll: '全部',
          filterText: '文本',
          filterFiles: '文件',
          searchPlaceholder: '搜索文件或文本...',
          clearSearch: '清空搜索',
          noMatchesTitle: '没有匹配的内容',
          noMatchesHint: '试试其他关键词，或清空搜索条件。',
          sharedText: '共享文本',
          sharedFiles: '共享文件',
          tapToCopy: '轻触整行即可复制',
          copyAll: '全部复制',
          downloadAll: '全部下载',
          copy: '复制',
          download: '下载',
          previewImage: '预览图片',
          close: '关闭',
          refresh: '刷新',
          retry: '重试',
          showMore: '展开全文',
          showLess: '收起',
          itemsOne: '1 项',
          itemsMany: '{n} 项',
          filesOne: '1 个文件',
          filesMany: '{n} 个文件',
          chars: '字符',
          pinned: '置顶',
          emptyTitle: '暂无共享内容',
          emptyHint: '在 Mac 上拖入文件或粘贴文本后，点击刷新即可查看。',
          privacy: '仅同一局域网内持有此链接的设备可查看内容。',
          copied: '已复制到剪贴板',
          copyFailed: '复制失败，请长按文本手动复制。',
          multipleDownloads: '浏览器可能询问是否允许多个下载。',
          refreshed: '已同步最新内容',
          refreshFailed: '刷新失败，请确认手机与 Mac 在同一 Wi-Fi 下。'
        }
      };

      const EXT_MAP = {
        image: new Set(['png', 'jpg', 'jpeg', 'gif', 'webp', 'svg', 'heic', 'heif', 'bmp', 'tiff', 'tif', 'ico', 'avif']),
        video: new Set(['mp4', 'mov', 'm4v', 'mkv', 'webm', 'avi', 'wmv', 'flv', '3gp']),
        audio: new Set(['mp3', 'm4a', 'wav', 'aac', 'flac', 'ogg', 'opus', 'aiff', 'wma']),
        archive: new Set(['zip', 'rar', '7z', 'tar', 'gz', 'tgz', 'bz2', 'xz', 'dmg', 'iso', 'pkg']),
        document: new Set(['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'md', 'rtf', 'csv', 'json', 'xml', 'yaml', 'yml', 'pages', 'numbers', 'key', 'epub', 'html', 'css', 'js', 'swift', 'py'])
      };

      function fileCategory(file) {
        const mime = (file.mimeType || '').toLowerCase();
        const name = (file.name || '').toLowerCase();
        const dot = name.lastIndexOf('.');
        const ext = dot >= 0 ? name.slice(dot + 1) : '';
        if (mime.startsWith('image/') || EXT_MAP.image.has(ext)) return 'image';
        if (mime.startsWith('video/') || EXT_MAP.video.has(ext)) return 'video';
        if (mime.startsWith('audio/') || EXT_MAP.audio.has(ext)) return 'audio';
        if (EXT_MAP.archive.has(ext) || mime.includes('zip') || mime.includes('tar') || mime.includes('gzip') || mime.includes('compressed') || mime.includes('7z') || mime.includes('rar')) return 'archive';
        if (EXT_MAP.document.has(ext) || mime.includes('pdf') || mime.startsWith('text/') || mime.includes('document') || mime.includes('spreadsheet') || mime.includes('presentation') || mime.includes('json') || mime.includes('xml')) return 'document';
        return 'default';
      }

      function isSafePreviewImage(file) {
        const mime = String(file.mimeType || '').split(';')[0].trim().toLowerCase();
        return SAFE_IMAGE_MIMES.has(mime);
      }

      function inlineImageUrl(file) {
        const sep = file.downloadPath.includes('?') ? '&' : '?';
        return `${file.downloadPath}${sep}inline=1`;
      }

      function extractUrls(text) {
        const matches = String(text || '').match(/https?:\/\/[^\s<>"'`]+/gi) || [];
        const seen = new Set();
        const urls = [];
        for (const raw of matches) {
          const cleaned = raw.replace(/[.,;:!?)\]}"']+$/g, '');
          try {
            const parsed = new URL(cleaned);
            if ((parsed.protocol === 'http:' || parsed.protocol === 'https:') && !seen.has(parsed.href)) {
              seen.add(parsed.href);
              urls.push(parsed);
              if (urls.length >= 4) break;
            }
          } catch {}
        }
        return urls;
      }

      function formatBytes(bytes) {
        const value = Number(bytes) || 0;
        if (value < 1024) return `${value} B`;
        const units = ['KB', 'MB', 'GB', 'TB'];
        let size = value / 1024;
        let idx = 0;
        while (size >= 1024 && idx < units.length - 1) {
          size /= 1024;
          idx += 1;
        }
        const decimals = size >= 100 ? 0 : 1;
        return `${size.toFixed(decimals)} ${units[idx]}`;
      }

      function formatDate(iso, currentLang) {
        const date = new Date(iso);
        if (Number.isNaN(date.getTime())) return '';
        try {
          return date.toLocaleString(currentLang === 'zh' ? 'zh-CN' : 'en-US', {
            month: 'short',
            day: 'numeric',
            hour: '2-digit',
            minute: '2-digit'
          });
        } catch {
          return date.toLocaleDateString();
        }
      }

      async function copyToClipboard(text) {
        if (navigator.clipboard && window.isSecureContext) {
          try {
            await navigator.clipboard.writeText(text);
            return;
          } catch {}
        }
        const area = document.createElement('textarea');
        area.value = text;
        area.readOnly = true;
        area.setAttribute('readonly', '');
        area.style.position = 'fixed';
        area.style.top = '-9999px';
        area.style.left = '-9999px';
        area.style.opacity = '0';
        document.body.appendChild(area);
        area.select();
        area.setSelectionRange(0, area.value.length);
        const ok = document.execCommand('copy');
        area.remove();
        if (!ok) throw new Error('copy-failed');
      }

      function resolveInitialLanguage() {
        const queryLang = new URLSearchParams(window.location.search).get('lang');
        if (queryLang === 'en' || queryLang === 'zh') return queryLang;
        try {
          const saved = localStorage.getItem('lan-transfer-language');
          if (saved === 'en' || saved === 'zh') return saved;
        } catch {}
        return 'en';
      }

      const $ = (id) => document.getElementById(id);
      let state = JSON.parse($('shared-data').textContent || '{"hostName":"","apiStatePath":"","files":[],"texts":[]}');
      let lang = resolveInitialLanguage();
      let activeFilter = 'all';
      let searchQuery = '';
      let isRefreshing = false;
      let loadError = false;
      const expandedTextIds = new Set();
      const copiedTimers = new Map();
      let toastTimer = null;

      const t = (key) => COPY[lang][key] || COPY.en[key] || key;

      function showToast(message) {
        const el = $('toast');
        el.textContent = message;
        el.hidden = false;
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => {
          el.hidden = true;
        }, 2200);
      }

      function flashCopied(button, row, id) {
        const key = id || 'global';
        if (copiedTimers.has(key)) clearTimeout(copiedTimers.get(key));
        button.classList.add('is-copied');
        button.replaceChildren(createIcon('check', 18));
        if (row) row.classList.add('just-copied');
        const timer = setTimeout(() => {
          button.classList.remove('is-copied');
          button.replaceChildren(createIcon('copy', 18));
          if (row) row.classList.remove('just-copied');
          copiedTimers.delete(key);
        }, 1600);
        copiedTimers.set(key, timer);
      }

      function openLightbox(file) {
        $('lightboxName').textContent = file.name;
        $('lightboxSize').textContent = formatBytes(file.size);
        $('lightboxDownload').href = file.downloadPath;
        $('lightboxDownload').download = file.name;
        $('lightboxDownloadLabel').textContent = t('download');
        $('lightboxClose').setAttribute('aria-label', t('close'));
        const img = $('lightboxImg');
        img.src = inlineImageUrl(file);
        img.alt = file.name;
        $('lightbox').hidden = false;
        document.body.style.overflow = 'hidden';
      }

      function closeLightbox() {
        $('lightbox').hidden = true;
        $('lightboxImg').src = '';
        document.body.style.overflow = '';
      }

      function mountStaticIcons() {
        $('refreshIcon').replaceChildren(createIcon('refresh', 18));
        $('errorIcon').replaceChildren(createIcon('alert', 18));
        $('searchIcon').replaceChildren(createIcon('search', 16));
        $('searchClearIcon').replaceChildren(createIcon('close', 15));
        $('emptyIcon').replaceChildren(createIcon('inbox', 24));
        $('noMatchesIcon').replaceChildren(createIcon('search', 24));
        $('emptyRefreshIcon').replaceChildren(createIcon('refresh', 16));
        $('copyAllIcon').replaceChildren(createIcon('copy', 16));
        $('downloadAllIcon').replaceChildren(createIcon('download', 16));
        $('lightboxDownloadIcon').replaceChildren(createIcon('download', 16));
        $('lightboxCloseIcon').replaceChildren(createIcon('close', 18));
      }

      function renderTexts(items) {
        const root = $('textList');
        root.replaceChildren();
        for (const item of items) {
          const row = document.createElement('div');
          row.className = 'item-row text-row';
          row.setAttribute('role', 'listitem');

          const content = document.createElement('div');
          content.className = 'item-content';

          const isLong = item.text.length > 240 || item.text.split('\n').length > 4;
          const isExpanded = expandedTextIds.has(item.id);

          const body = document.createElement('p');
          body.className = 'text-body' + (isLong && !isExpanded ? ' is-clamped' : '');
          body.textContent = item.text;
          content.appendChild(body);

          const urls = extractUrls(item.text);
          if (urls.length > 0) {
            const chipBar = document.createElement('div');
            chipBar.className = 'url-chips';
            for (const parsed of urls) {
              const chip = document.createElement('a');
              chip.className = 'url-chip';
              chip.href = parsed.href;
              chip.target = '_blank';
              chip.rel = 'noopener noreferrer';
              const label = document.createElement('span');
              label.className = 'url-chip-label';
              label.textContent = parsed.host + (parsed.pathname && parsed.pathname !== '/' ? parsed.pathname : '');
              chip.append(createIcon('externalLink', 13), label);
              chipBar.appendChild(chip);
            }
            content.appendChild(chipBar);
          }

          if (isLong) {
            const toggleBtn = document.createElement('button');
            toggleBtn.type = 'button';
            toggleBtn.className = 'expand-btn';
            toggleBtn.setAttribute('aria-expanded', String(isExpanded));
            const label = document.createElement('span');
            label.textContent = isExpanded ? t('showLess') : t('showMore');
            toggleBtn.append(label, createIcon(isExpanded ? 'chevronUp' : 'chevronDown', 15));
            toggleBtn.addEventListener('click', (event) => {
              event.stopPropagation();
              if (expandedTextIds.has(item.id)) {
                expandedTextIds.delete(item.id);
              } else {
                expandedTextIds.add(item.id);
              }
              render();
            });
            content.appendChild(toggleBtn);
          }

          const meta = document.createElement('div');
          meta.className = 'item-meta';
          if (item.isPinned) {
            row.classList.add('is-pinned');
            const badge = document.createElement('span');
            badge.className = 'pin-badge';
            badge.textContent = t('pinned');
            meta.appendChild(badge);
          }
          const formattedDate = formatDate(item.createdAt, lang);
          meta.appendChild(document.createTextNode(`${item.text.length.toLocaleString()} ${t('chars')}${formattedDate ? ' · ' + formattedDate : ''}`));
          content.appendChild(meta);

          const copyBtn = document.createElement('button');
          copyBtn.type = 'button';
          copyBtn.className = 'icon-btn';
          copyBtn.setAttribute('aria-label', t('copy'));
          copyBtn.title = t('copy');
          copyBtn.appendChild(createIcon('copy', 18));

          const triggerCopy = async () => {
            try {
              await copyToClipboard(item.text);
              flashCopied(copyBtn, row, item.id);
              showToast(t('copied'));
            } catch {
              showToast(t('copyFailed'));
            }
          };

          copyBtn.addEventListener('click', (event) => {
            event.stopPropagation();
            triggerCopy();
          });

          row.addEventListener('click', (event) => {
            if (event.target.closest('a, button')) return;
            const selection = window.getSelection ? String(window.getSelection()) : '';
            if (selection && selection.trim().length > 0) return;
            triggerCopy();
          });

          row.append(content, copyBtn);
          root.appendChild(row);
        }
      }

      function renderFiles(items) {
        const root = $('fileList');
        root.replaceChildren();
        for (const file of items) {
          const category = fileCategory(file);
          const row = document.createElement('div');
          row.className = 'item-row file-row';
          row.setAttribute('role', 'listitem');

          const makeCategoryTile = () => {
            const tile = document.createElement('div');
            tile.className = 'file-tile';
            tile.dataset.category = category;
            tile.appendChild(createIcon(category, 20));
            return tile;
          };

          let visualEl;
          if (isSafePreviewImage(file)) {
            const btn = document.createElement('button');
            btn.type = 'button';
            btn.className = 'thumb-btn';
            btn.setAttribute('aria-label', `${t('previewImage')} ${file.name}`);
            btn.title = t('previewImage');
            const img = document.createElement('img');
            img.className = 'thumb-img';
            img.src = inlineImageUrl(file);
            img.alt = file.name;
            img.loading = 'lazy';
            img.addEventListener('error', () => {
              btn.replaceWith(makeCategoryTile());
            });
            btn.appendChild(img);
            btn.addEventListener('click', () => openLightbox(file));
            visualEl = btn;
          } else {
            visualEl = makeCategoryTile();
          }

          const content = document.createElement('div');
          content.className = 'item-content';

          const name = document.createElement('p');
          name.className = 'file-name';
          name.textContent = file.name;
          name.title = file.name;

          const meta = document.createElement('div');
          meta.className = 'item-meta';
          if (file.isPinned) {
            row.classList.add('is-pinned');
            const badge = document.createElement('span');
            badge.className = 'pin-badge';
            badge.textContent = t('pinned');
            meta.appendChild(badge);
          }
          const formattedDate = formatDate(file.createdAt, lang);
          meta.appendChild(document.createTextNode(`${formatBytes(file.size)}${formattedDate ? ' · ' + formattedDate : ''}`));
          content.append(name, meta);

          const link = document.createElement('a');
          link.className = 'icon-btn';
          link.href = file.downloadPath;
          link.download = file.name;
          link.setAttribute('aria-label', `${t('download')} ${file.name}`);
          link.title = t('download');
          link.appendChild(createIcon('download', 18));

          row.append(visualEl, content, link);
          root.appendChild(row);
        }
      }

      function render() {
        const textsCount = state.texts.length;
        const filesCount = state.files.length;
        const totalCount = textsCount + filesCount;
        const hasBoth = textsCount > 0 && filesCount > 0;
        if (!hasBoth) activeFilter = 'all';

        const needle = searchQuery.trim().toLowerCase();
        const filteredTexts = needle
          ? state.texts.filter((item) => item.text.toLowerCase().includes(needle))
          : state.texts;
        const filteredFiles = needle
          ? state.files.filter((file) => file.name.toLowerCase().includes(needle))
          : state.files;

        document.documentElement.lang = lang === 'zh' ? 'zh-CN' : 'en';
        document.title = t('brand');

        document.querySelectorAll('[data-i18n]').forEach((el) => {
          el.textContent = t(el.dataset.i18n);
        });
        document.querySelectorAll('[data-lang]').forEach((btn) => {
          const active = btn.dataset.lang === lang;
          btn.classList.toggle('active', active);
          btn.setAttribute('aria-pressed', String(active));
        });

        $('refreshBtn').setAttribute('aria-label', t('refresh'));
        $('refreshBtn').title = t('refresh');
        $('refreshBtn').classList.toggle('is-spinning', isRefreshing);
        $('refreshBtn').disabled = isRefreshing;

        $('connectionBadge').textContent = state.hostName
          ? `${t('direct')} · ${state.hostName}`
          : t('direct');
        $('heroTitle').textContent = t('ready');
        $('heroSubtitle').textContent = t('subtitle');
        $('privacyNote').textContent = t('privacy');

        $('heroActions').hidden = totalCount === 0;
        $('copyAllBtn').hidden = textsCount === 0;
        $('copyAllLabel').textContent = t('copyAll');
        $('downloadAllBtn').hidden = filesCount === 0;
        $('downloadAllLabel').textContent = t('downloadAll');

        $('errorBanner').hidden = !loadError;
        $('errorText').textContent = t('refreshFailed');
        $('retryBtn').textContent = t('retry');

        const showSearch = totalCount >= 5 || needle.length > 0;
        $('controlsBar').hidden = !hasBoth && !showSearch;
        $('filterBar').hidden = !hasBoth;
        if (hasBoth) {
          $('filterAll').textContent = `${t('filterAll')} (${totalCount})`;
          $('filterText').textContent = `${t('filterText')} (${textsCount})`;
          $('filterFiles').textContent = `${t('filterFiles')} (${filesCount})`;
          document.querySelectorAll('.seg-btn').forEach((pill) => {
            const active = pill.dataset.filter === activeFilter;
            pill.classList.toggle('active', active);
            pill.setAttribute('aria-pressed', String(active));
          });
        }

        $('searchWrap').hidden = !showSearch;
        $('searchInput').placeholder = t('searchPlaceholder');
        $('searchClear').hidden = searchQuery.length === 0;

        const showSkeleton = isRefreshing && totalCount === 0;
        $('loadingCard').hidden = !showSkeleton;
        $('emptyCard').hidden = showSkeleton || totalCount > 0;
        $('emptyTitle').textContent = t('emptyTitle');
        $('emptyHint').textContent = t('emptyHint');
        $('emptyRefreshLabel').textContent = t('refresh');

        const showTexts = filteredTexts.length > 0 && (activeFilter === 'all' || activeFilter === 'text');
        const showFiles = filteredFiles.length > 0 && (activeFilter === 'all' || activeFilter === 'files');
        const showNoMatches = totalCount > 0 && !showTexts && !showFiles;

        $('noMatchesCard').hidden = !showNoMatches;
        $('noMatchesTitle').textContent = t('noMatchesTitle');
        $('noMatchesHint').textContent = t('noMatchesHint');
        $('clearSearchBtn').textContent = t('clearSearch');

        $('textCard').hidden = !showTexts;
        $('textTitle').textContent = t('sharedText');
        $('textSummary').textContent = filteredTexts.length === 1
          ? t('itemsOne')
          : t('itemsMany').replace('{n}', String(filteredTexts.length));
        $('tapCopyHint').textContent = t('tapToCopy');

        const totalBytes = filteredFiles.reduce((sum, f) => sum + (Number(f.size) || 0), 0);
        const filesCountText = filteredFiles.length === 1
          ? t('filesOne')
          : t('filesMany').replace('{n}', String(filteredFiles.length));
        $('fileCard').hidden = !showFiles;
        $('fileTitle').textContent = t('sharedFiles');
        $('fileSummary').textContent = `${filesCountText} · ${formatBytes(totalBytes)}`;

        if (showTexts) {
          renderTexts(filteredTexts);
        } else {
          $('textList').replaceChildren();
        }
        if (showFiles) {
          renderFiles(filteredFiles);
        } else {
          $('fileList').replaceChildren();
        }
      }

      async function refreshState(silent = false) {
        if (isRefreshing || !state.apiStatePath) return;
        isRefreshing = true;
        loadError = false;
        render();
        try {
          const response = await fetch(state.apiStatePath, { cache: 'no-store' });
          if (!response.ok) throw new Error('http-error');
          const fresh = await response.json();
          if (fresh && Array.isArray(fresh.files) && Array.isArray(fresh.texts)) {
            state = {
              hostName: fresh.hostName ?? state.hostName,
              apiStatePath: fresh.apiStatePath || state.apiStatePath,
              files: fresh.files,
              texts: fresh.texts
            };
          }
          if (!silent) showToast(t('refreshed'));
        } catch {
          loadError = true;
        } finally {
          isRefreshing = false;
          render();
        }
      }

      $('langSwitch').addEventListener('click', (event) => {
        const button = event.target.closest('[data-lang]');
        if (!button) return;
        const nextLang = button.dataset.lang;
        if (nextLang !== 'en' && nextLang !== 'zh') return;
        lang = nextLang;
        try {
          localStorage.setItem('lan-transfer-language', lang);
        } catch {}
        try {
          const url = new URL(window.location.href);
          if (url.searchParams.has('lang')) {
            url.searchParams.set('lang', lang);
            window.history.replaceState(null, '', url.toString());
          }
        } catch {}
        render();
      });

      $('filterBar').addEventListener('click', (event) => {
        const button = event.target.closest('[data-filter]');
        if (!button) return;
        activeFilter = button.dataset.filter || 'all';
        render();
      });

      $('searchInput').addEventListener('input', (event) => {
        searchQuery = event.target.value || '';
        render();
      });

      const resetSearch = () => {
        searchQuery = '';
        $('searchInput').value = '';
        render();
      };
      $('searchClear').addEventListener('click', resetSearch);
      $('clearSearchBtn').addEventListener('click', resetSearch);

      $('refreshBtn').addEventListener('click', () => refreshState(false));
      $('retryBtn').addEventListener('click', () => refreshState(false));
      $('emptyRefreshBtn').addEventListener('click', () => refreshState(false));

      $('lightboxBackdrop').addEventListener('click', closeLightbox);
      $('lightboxClose').addEventListener('click', closeLightbox);
      document.addEventListener('keydown', (event) => {
        if (event.key === 'Escape' && !$('lightbox').hidden) {
          closeLightbox();
        }
      });

      $('copyAllBtn').addEventListener('click', async () => {
        if (!state.texts.length) return;
        try {
          await copyToClipboard(state.texts.map((item) => item.text).join('\n\n'));
          showToast(t('copied'));
        } catch {
          showToast(t('copyFailed'));
        }
      });

      $('downloadAllBtn').addEventListener('click', async () => {
        if (!state.files.length) return;
        if (state.files.length > 1) showToast(t('multipleDownloads'));
        for (let i = 0; i < state.files.length; i += 1) {
          const file = state.files[i];
          const link = document.createElement('a');
          link.href = file.downloadPath;
          link.download = file.name;
          document.body.appendChild(link);
          link.click();
          link.remove();
          if (i < state.files.length - 1) {
            await new Promise((resolve) => setTimeout(resolve, 260));
          }
        }
      });

      mountStaticIcons();
      render();
    })();
    """#
}
