/* =========================================================================
   Vaibhav Games — Android Native Bridge
   Connects the bundled offline web games & WASM engines (Stockfish 19,
   Sharp, Scan 3.1) to the Flutter shell inspired by lichess-org/mobile.
   ========================================================================= */
(function () {
  "use strict";

  const STORE_KEY = "vaibhav_games_data_v1";
  const UI_THEME_KEY = "vaibhav_games_ui_theme_v1";
  const BOARD_THEME_KEY = "vaibhav_games_board_theme_v1";
  const SOUND_PACK_KEY = "vaibhav_games_sound_pack_v1";
  const PIECE_THEMES_KEY = "vaibhav_games_piece_themes_v1";
  const LEGACY_TTT_KEY = "vaibhav_ttt_scores_v1";
  const SYNCED_KEYS = new Set([
    STORE_KEY,
    UI_THEME_KEY,
    BOARD_THEME_KEY,
    SOUND_PACK_KEY,
    PIECE_THEMES_KEY,
    LEGACY_TTT_KEY,
  ]);
  const THEME_KEYS = new Set([
    UI_THEME_KEY,
    BOARD_THEME_KEY,
    SOUND_PACK_KEY,
    PIECE_THEMES_KEY,
  ]);
  const GAME_IDS = new Set([
    "arimaa",
    "chess",
    "connect-four",
    "draughts",
    "go",
    "othello",
    "shogi",
    "tic-tac-toe",
  ]);

  let suppressSync = false;
  let syncTimer = null;
  let pendingStoreSync = false;
  let pendingThemeSync = false;

  function post(payload) {
    try {
      if (window.VaibhavAndroid && typeof window.VaibhavAndroid.postMessage === "function") {
        window.VaibhavAndroid.postMessage(JSON.stringify(payload));
        return true;
      }
    } catch (_) {
      // Ignore bridge errors in browser fallback mode
    }
    return false;
  }

  // Disable service worker registration inside the Android app since all
  // assets and WASM binaries are served directly from local APK assets.
  if (typeof navigator !== "undefined" && navigator.serviceWorker) {
    const origRegister = navigator.serviceWorker.register;
    if (typeof origRegister === "function") {
      navigator.serviceWorker.register = function () {
        return Promise.resolve({
          active: null,
          installing: null,
          waiting: null,
          scope: "/",
          update: () => Promise.resolve(),
          unregister: () => Promise.resolve(true),
        });
      };
    }
  }

  function applySeed() {
    const seed = window.__VAIBHAV_SEED__;
    if (!seed || typeof seed !== "object") return;
    suppressSync = true;
    try {
      if (seed.storeJson && typeof seed.storeJson === "string") {
        window.localStorage.setItem(STORE_KEY, seed.storeJson);
      }
      if (seed.uiTheme === "dark" || seed.uiTheme === "light") {
        window.localStorage.setItem(UI_THEME_KEY, seed.uiTheme);
        document.documentElement.dataset.theme = seed.uiTheme;
      }
      if (seed.boardTheme && typeof seed.boardTheme === "string") {
        window.localStorage.setItem(BOARD_THEME_KEY, seed.boardTheme);
        document.documentElement.dataset.boardTheme = seed.boardTheme;
      }
      if (seed.soundPack && typeof seed.soundPack === "string") {
        window.localStorage.setItem(SOUND_PACK_KEY, seed.soundPack);
      }
      if (seed.pieceThemes && typeof seed.pieceThemes === "object") {
        window.localStorage.setItem(PIECE_THEMES_KEY, JSON.stringify(seed.pieceThemes));
      } else if (seed.pieceThemesJson && typeof seed.pieceThemesJson === "string") {
        window.localStorage.setItem(PIECE_THEMES_KEY, seed.pieceThemesJson);
      }
      if (seed.compactChrome !== false) {
        document.documentElement.dataset.vaibhavChrome = "compact";
      } else {
        document.documentElement.dataset.vaibhavChrome = "full";
      }
    } catch (_) {
      // Ignore storage errors
    } finally {
      suppressSync = false;
    }
  }

  function scheduleSync(kind) {
    if (suppressSync) return;
    if (kind === "store") pendingStoreSync = true;
    if (kind === "theme") pendingThemeSync = true;
    if (syncTimer !== null) return;
    syncTimer = setTimeout(() => {
      syncTimer = null;
      if (pendingStoreSync) {
        pendingStoreSync = false;
        try {
          const storeJson = window.localStorage.getItem(STORE_KEY);
          if (storeJson) {
            post({ type: "store_updated", storeJson });
          }
        } catch (_) {}
      }
      if (pendingThemeSync) {
        pendingThemeSync = false;
        try {
          post({
            type: "theme_updated",
            uiTheme: window.localStorage.getItem(UI_THEME_KEY) || "dark",
            boardTheme: window.localStorage.getItem(BOARD_THEME_KEY) || "brown",
            soundPack: window.localStorage.getItem(SOUND_PACK_KEY) || "standard",
            pieceThemesJson: window.localStorage.getItem(PIECE_THEMES_KEY) || "{}",
          });
        } catch (_) {}
      }
    }, 120);
  }

  function hookLocalStorage() {
    try {
      const proto = window.Storage && window.Storage.prototype;
      if (!proto || proto.__vaibhavHooked) return;
      const origSet = proto.setItem;
      const origRemove = proto.removeItem;
      const origClear = proto.clear;

      proto.setItem = function (key, value) {
        const res = origSet.call(this, key, value);
        if (this === window.localStorage && SYNCED_KEYS.has(String(key))) {
          scheduleSync(THEME_KEYS.has(String(key)) ? "theme" : "store");
        }
        return res;
      };

      proto.removeItem = function (key) {
        const res = origRemove.call(this, key);
        if (this === window.localStorage && SYNCED_KEYS.has(String(key))) {
          scheduleSync(THEME_KEYS.has(String(key)) ? "theme" : "store");
        }
        return res;
      };

      proto.clear = function () {
        const res = origClear.call(this);
        if (this === window.localStorage) {
          scheduleSync("store");
        }
        return res;
      };

      Object.defineProperty(proto, "__vaibhavHooked", { value: true, enumerable: false });
    } catch (_) {
      // Ignore if storage prototype is locked
    }
  }

  function hookClipboard() {
    if (!navigator.clipboard) {
      try {
        Object.defineProperty(navigator, "clipboard", {
          value: {},
          configurable: true,
        });
      } catch (_) {
        return;
      }
    }
    const origWrite =
      typeof navigator.clipboard.writeText === "function"
        ? navigator.clipboard.writeText.bind(navigator.clipboard)
        : null;

    navigator.clipboard.writeText = async function (text) {
      const str = String(text ?? "");
      if (post({ type: "copy_text", text: str })) {
        return;
      }
      if (origWrite) {
        return origWrite(str);
      }
    };
  }

  function hookDownloads() {
    const blobMap = new Map();
    if (window.URL && typeof window.URL.createObjectURL === "function") {
      const origCreate = window.URL.createObjectURL.bind(window.URL);
      const origRevoke = window.URL.revokeObjectURL.bind(window.URL);
      window.URL.createObjectURL = function (obj) {
        const url = origCreate(obj);
        if (obj instanceof Blob) {
          blobMap.set(url, obj);
        }
        return url;
      };
      window.URL.revokeObjectURL = function (url) {
        setTimeout(() => blobMap.delete(url), 1500);
        return origRevoke(url);
      };
    }

    const origClick = HTMLAnchorElement.prototype.click;
    HTMLAnchorElement.prototype.click = function () {
      const downloadName = this.getAttribute("download");
      const href = this.getAttribute("href") || "";
      if (downloadName && href.startsWith("blob:")) {
        const blob = blobMap.get(href);
        if (blob && typeof blob.text === "function") {
          blob
            .text()
            .then((content) => {
              if (!post({ type: "download_file", filename: downloadName, content })) {
                origClick.call(this);
              }
            })
            .catch(() => origClick.call(this));
          return;
        }
      }
      return origClick.call(this);
    };
  }

  function hookLinks() {
    document.addEventListener(
      "click",
      (e) => {
        const anchor = e.target && e.target.closest ? e.target.closest("a[href]") : null;
        if (!anchor) return;
        const rawHref = anchor.getAttribute("href") || "";
        if (!rawHref || rawHref.startsWith("#") || rawHref.startsWith("javascript:")) return;

        let url;
        try {
          url = new URL(anchor.href, window.location.href);
        } catch (_) {
          return;
        }

        // External links -> open in Android browser
        if (url.origin !== window.location.origin) {
          e.preventDefault();
          e.stopPropagation();
          post({ type: "open_url", url: url.href });
          return;
        }

        // Same-origin links -> route through Flutter navigation
        const segments = url.pathname.split("/").filter(Boolean);
        if (segments.length === 0 || (segments.length === 1 && segments[0] === "index.html")) {
          e.preventDefault();
          e.stopPropagation();
          post({ type: "go_home" });
          return;
        }
        const gameCandidate = segments[0];
        if (GAME_IDS.has(gameCandidate)) {
          const currentSegments = window.location.pathname.split("/").filter(Boolean);
          const currentGame = currentSegments[0] || "";
          if (gameCandidate !== currentGame || url.search) {
            e.preventDefault();
            e.stopPropagation();
            post({ type: "open_game", gameId: gameCandidate, query: url.search });
          }
        }
      },
      true
    );
  }

  function hookHaptics() {
    document.addEventListener(
      "pointerdown",
      (e) => {
        const target = e.target && e.target.closest
          ? e.target.closest(".square, .cell, .board-cell, .col-btn, .shogi-sq, .go-intersection, button.btn, .chip-btn")
          : null;
        if (target) {
          post({ type: "haptic", kind: "selection" });
        }
      },
      { passive: true }
    );
  }

  // Expose live update methods for Flutter -> WebView sync
  window.__vaibhavAndroid = {
    applyTheme(uiTheme, boardTheme) {
      suppressSync = true;
      try {
        if (window.VaibhavTheme) {
          if (uiTheme === "dark" || uiTheme === "light") {
            window.VaibhavTheme.setUiTheme(uiTheme);
          }
          if (boardTheme) {
            window.VaibhavTheme.setBoardTheme(boardTheme);
          }
        } else {
          if (uiTheme === "dark" || uiTheme === "light") {
            window.localStorage.setItem(UI_THEME_KEY, uiTheme);
            document.documentElement.dataset.theme = uiTheme;
          }
          if (boardTheme) {
            window.localStorage.setItem(BOARD_THEME_KEY, boardTheme);
            document.documentElement.dataset.boardTheme = boardTheme;
          }
        }
      } finally {
        suppressSync = false;
      }
    },
    applyStore(storeJson) {
      suppressSync = true;
      try {
        if (typeof storeJson === "string" && storeJson.length > 0) {
          window.localStorage.setItem(STORE_KEY, storeJson);
        }
      } finally {
        suppressSync = false;
      }
      window.dispatchEvent(new Event("storage"));
    },
    applySound(enabled) {
      try {
        if (window.VaibhavStorage && typeof window.VaibhavStorage.setSoundEnabled === "function") {
          window.VaibhavStorage.setSoundEnabled(Boolean(enabled));
        }
        window.dispatchEvent(
          new StorageEvent("storage", { key: STORE_KEY })
        );
      } catch (_) {}
    },
    applySoundPack(packId) {
      suppressSync = true;
      try {
        if (typeof packId !== "string" || !packId) return;
        if (window.VaibhavSounds && typeof window.VaibhavSounds.setPack === "function") {
          window.VaibhavSounds.setPack(packId);
        } else {
          window.localStorage.setItem(SOUND_PACK_KEY, packId);
          document.dispatchEvent(
            new CustomEvent("vaibhav:sound-pack-change", { detail: { pack: packId } })
          );
        }
      } catch (_) {
        // ignore
      } finally {
        suppressSync = false;
      }
    },
    applyPieceThemes(pieceThemes) {
      suppressSync = true;
      try {
        const map = typeof pieceThemes === "string" ? JSON.parse(pieceThemes) : pieceThemes;
        if (!map || typeof map !== "object") return;
        if (window.VaibhavPieces && typeof window.VaibhavPieces.setPieceTheme === "function") {
          for (const [gameId, themeId] of Object.entries(map)) {
            if (typeof themeId === "string" && themeId) {
              if (window.VaibhavPieces.getPieceTheme(gameId) !== themeId) {
                window.VaibhavPieces.setPieceTheme(gameId, themeId);
              }
            }
          }
        } else {
          window.localStorage.setItem(PIECE_THEMES_KEY, JSON.stringify(map));
        }
      } catch (_) {
        // ignore
      } finally {
        suppressSync = false;
      }
    },
    setCompactChrome(compact) {
      document.documentElement.dataset.vaibhavChrome = compact ? "compact" : "full";
    },
    getStoreJson() {
      try {
        return window.localStorage.getItem(STORE_KEY) || "";
      } catch (_) {
        return "";
      }
    },
  };

  // Run synchronous hooks immediately before page scripts execute
  applySeed();
  hookLocalStorage();
  hookClipboard();
  hookDownloads();

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      hookLinks();
      hookHaptics();
      post({ type: "page_ready", path: window.location.pathname });
    });
  } else {
    hookLinks();
    hookHaptics();
    post({ type: "page_ready", path: window.location.pathname });
  }
})();
