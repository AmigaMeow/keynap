import React, { useEffect, useMemo, useState } from 'react';
import { invoke } from '@tauri-apps/api/core';
import { listen } from '@tauri-apps/api/event';
import { detectSystemLanguage, getCopy, LANGUAGES, LangCode } from './i18n';
import { SlideToUnlock } from './SlideToUnlock';

type Surface = 'black' | 'white' | 'gray';
type TabMode = 'clean' | 'focus';

interface LockConfig {
  surface: Surface;
  mode: 'clean' | 'break';
  durationSec: number;
  showOverlay: boolean;
}

interface LockStatus {
  active: boolean;
  blockedCount: number;
  lastKey: string;
  config: LockConfig;
  cleanHotkey: string;
}

interface BlockedKeyEvent {
  vkCode: number;
  keyLabel: string;
  totalBlocked: number;
}

interface PlatformInfo {
  os: string;
  backend: string;
  blocksWinKey: boolean;
  blocksMediaKeys: boolean;
  keepsMouseActive: boolean;
  emergencyShortcut: string;
  osReservedNote: string;
}

function isTauriRuntime(): boolean {
  return typeof window !== 'undefined' && '__TAURI_INTERNALS__' in window;
}

function formatMMSS(sec: number): string {
  const s = Math.max(0, sec);
  const m = Math.floor(s / 60);
  const r = s % 60;
  return `${m < 10 ? '0' : ''}${m}:${r < 10 ? '0' : ''}${r}`;
}

function parseOverlayParams() {
  const hash = window.location.hash || '';
  if (!hash.startsWith('#overlay')) return null;
  const q = hash.includes('?') ? hash.split('?')[1] : '';
  const sp = new URLSearchParams(q);
  const surface = (sp.get('surface') as Surface) || 'black';
  const mode = sp.get('mode') === 'break' ? 'break' : 'clean';
  const durationSec = parseInt(sp.get('duration') || '0', 10) || 0;
  const isPrimary = sp.get('primary') !== '0';
  return { surface, mode, durationSec, isPrimary };
}

const OverlayView: React.FC<{
  surface: Surface;
  durationSec: number;
  isPrimary: boolean;
  lang: LangCode;
}> = ({ surface, durationSec, isPrimary, lang }) => {
  const t = getCopy(lang);
  const [blockedCount, setBlockedCount] = useState(0);
  const [lastKey, setLastKey] = useState('');
  const [remaining, setRemaining] = useState(durationSec);

  useEffect(() => {
    let unlisten: (() => void) | undefined;
    if (isTauriRuntime()) {
      listen<BlockedKeyEvent>('keynap://blocked-key', (ev) => {
        setBlockedCount(ev.payload.totalBlocked);
        setLastKey(ev.payload.keyLabel);
      }).then((fn) => {
        unlisten = fn;
      });
    }
    return () => {
      if (unlisten) unlisten();
    };
  }, []);

  useEffect(() => {
    if (durationSec <= 0) return;
    const id = window.setInterval(() => {
      setRemaining((prev) => {
        if (prev <= 1) {
          window.clearInterval(id);
          if (isTauriRuntime()) invoke('stop_lock').catch(() => {});
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(id);
  }, [durationSec]);

  const handleUnlock = () => {
    if (isTauriRuntime()) {
      invoke('stop_lock').catch(() => {});
    }
  };

  const isLight = surface === 'white';

  return (
    <div className={`kn-overlay kn-surf-${surface}`}>
      {isPrimary && (
        <div className="kn-overlay-hud">
          {durationSec > 0 && <div className="kn-overlay-timer">{formatMMSS(remaining)}</div>}
          <div className="kn-overlay-counter">
            <strong>{blockedCount}</strong>
            <span>{t.blockedKeys}</span>
            {lastKey && <kbd>{lastKey}</kbd>}
          </div>
          <p className="kn-overlay-sub">{t.mouseFreeHint}</p>
          <SlideToUnlock label={t.slideToUnlock} lightSurface={isLight} onUnlock={handleUnlock} />
          <p className="kn-overlay-emg">{t.emergencyHint}</p>
        </div>
      )}
    </div>
  );
};

export const App: React.FC = () => {
  const overlayParams = useMemo(() => parseOverlayParams(), []);
  const [lang, setLang] = useState<LangCode>(() => detectSystemLanguage());
  const t = getCopy(lang);

  const [tab, setTab] = useState<TabMode>('clean');
  const [surface, setSurface] = useState<Surface>('black');
  const [durationSec, setDurationSec] = useState<number>(0);
  const [locked, setLocked] = useState(false);
  const [blockedCount, setBlockedCount] = useState(0);
  const [hotkey, setHotkey] = useState('Ctrl+Alt+Shift+C');
  const [recordingHotkey, setRecordingHotkey] = useState(false);
  const [hotkeyError, setHotkeyError] = useState('');
  const [lockError, setLockError] = useState('');
  const [platform, setPlatform] = useState<PlatformInfo | null>(null);

  // Focus timer state (25m focus + 5m break with optional black screen lock)
  const [focusRunning, setFocusRunning] = useState(false);
  const [focusRemaining, setFocusRemaining] = useState(25 * 60);
  const [breakMaskOn, setBreakMaskOn] = useState(true);

  useEffect(() => {
    if (!isTauriRuntime() || overlayParams) return;
    invoke<PlatformInfo>('get_platform_info').then(setPlatform).catch(() => {});
    invoke<LockStatus>('get_lock_status')
      .then((st) => {
        setLocked(st.active);
        setBlockedCount(st.blockedCount);
        setHotkey(st.cleanHotkey);
      })
      .catch(() => {});

    let unlistenState: (() => void) | undefined;
    let unlistenKey: (() => void) | undefined;

    listen<LockStatus>('keynap://lock-state', (ev) => {
      setLocked(ev.payload.active);
      setBlockedCount(ev.payload.blockedCount);
    }).then((fn) => {
      unlistenState = fn;
    });

    listen<BlockedKeyEvent>('keynap://blocked-key', (ev) => {
      setBlockedCount(ev.payload.totalBlocked);
    }).then((fn) => {
      unlistenKey = fn;
    });

    return () => {
      if (unlistenState) unlistenState();
      if (unlistenKey) unlistenKey();
    };
  }, [overlayParams]);

  // Focus countdown tick
  useEffect(() => {
    if (!focusRunning) return;
    const id = window.setInterval(() => {
      setFocusRemaining((prev) => {
        if (prev <= 1) {
          setFocusRunning(false);
          if (breakMaskOn && isTauriRuntime()) {
            invoke('start_lock', {
              config: {
                surface: 'black',
                mode: 'break',
                durationSec: 300,
                showOverlay: true,
              },
            }).catch(() => {});
          }
          return 25 * 60;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(id);
  }, [focusRunning, breakMaskOn]);

  // Shortcut recorder handler
  useEffect(() => {
    if (!recordingHotkey) return;
    const onKeyDown = (e: KeyboardEvent) => {
      e.preventDefault();
      e.stopPropagation();
      if (e.key === 'Escape') {
        setRecordingHotkey(false);
        return;
      }
      if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) return;
      const parts: string[] = [];
      if (e.ctrlKey) parts.push('Ctrl');
      if (e.altKey) parts.push('Alt');
      if (e.shiftKey) parts.push('Shift');
      const mainKey = e.key.length === 1 ? e.key.toUpperCase() : e.key;
      parts.push(mainKey);
      const combo = parts.join('+');
      setRecordingHotkey(false);
      setHotkeyError('');

      if (isTauriRuntime()) {
        invoke<string>('set_clean_hotkey', { shortcut: combo })
          .then((saved) => setHotkey(saved))
          .catch((err) => setHotkeyError(String(err)));
      } else {
        setHotkey(combo);
      }
    };
    window.addEventListener('keydown', onKeyDown, true);
    return () => window.removeEventListener('keydown', onKeyDown, true);
  }, [recordingHotkey]);

  if (overlayParams) {
    return (
      <OverlayView
        surface={overlayParams.surface}
        durationSec={overlayParams.durationSec}
        isPrimary={overlayParams.isPrimary}
        lang={lang}
      />
    );
  }

  const toggleCleanLock = async () => {
    setLockError('');
    if (!isTauriRuntime()) {
      setLocked((v) => !v);
      return;
    }
    try {
      if (locked) {
        const st = await invoke<LockStatus>('stop_lock');
        setLocked(st.active);
      } else {
        const st = await invoke<LockStatus>('start_lock', {
          config: {
            surface,
            mode: 'clean',
            durationSec,
            showOverlay: true,
          },
        });
        setLocked(st.active);
      }
    } catch (err) {
      setLockError(String(err));
    }
  };

  const handleLangChange = (next: LangCode) => {
    setLang(next);
    localStorage.setItem('keynap_lang', next);
  };

  return (
    <div className="kn-shell">
      <header className="kn-header">
        <div className="kn-brand">
          <span className={`kn-led ${locked ? 'is-live' : ''}`} />
          <strong>{t.appName}</strong>
          <span className="kn-ver">
            {platform?.os === 'linux' ? 'LINUX' : platform?.os === 'windows' ? 'WIN' : 'DESKTOP'}
          </span>
        </div>
        <select
          className="kn-lang-select"
          aria-label={t.langLabel}
          value={lang}
          onChange={(e) => handleLangChange(e.target.value as LangCode)}
        >
          {LANGUAGES.map((l) => (
            <option key={l.code} value={l.code}>
              {l.label}
            </option>
          ))}
        </select>
      </header>

      <nav className="kn-tabs" role="tablist">
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'clean'}
          className={`kn-tab ${tab === 'clean' ? 'is-active' : ''}`}
          onClick={() => setTab('clean')}
        >
          {t.tabClean}
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'focus'}
          className={`kn-tab ${tab === 'focus' ? 'is-active' : ''}`}
          onClick={() => setTab('focus')}
        >
          {t.tabFocus}
        </button>
      </nav>

      <main className="kn-body">
        {tab === 'clean' ? (
          <div className="kn-panel">
            <div className="kn-field">
              <label className="kn-label">{t.surfaceLabel}</label>
              <div className="kn-surface-row">
                {(['black', 'white', 'gray'] as Surface[]).map((s) => (
                  <button
                    key={s}
                    type="button"
                    className={`kn-surface-opt ${surface === s ? 'is-active' : ''}`}
                    onClick={() => setSurface(s)}
                  >
                    <span className={`kn-chip kn-chip-${s}`} />
                    <span>
                      {s === 'black'
                        ? t.surfaceBlack
                        : s === 'white'
                        ? t.surfaceWhite
                        : t.surfaceGray}
                    </span>
                  </button>
                ))}
              </div>
            </div>

            <div className="kn-field">
              <label className="kn-label">{t.durationLabel}</label>
              <div className="kn-seg-row">
                {[0, 30, 60, 120].map((sec) => (
                  <button
                    key={sec}
                    type="button"
                    className={`kn-seg-btn ${durationSec === sec ? 'is-active' : ''}`}
                    onClick={() => setDurationSec(sec)}
                  >
                    {sec === 0 ? t.unlimited : `${sec}s`}
                  </button>
                ))}
              </div>
            </div>

            <div className="kn-field kn-hotkey-row">
              <span className="kn-label">{t.hotkeyLabel}</span>
              <button
                type="button"
                className={`kn-keycap ${recordingHotkey ? 'is-recording' : ''}`}
                onClick={() => setRecordingHotkey((v) => !v)}
                title={t.hotkeyHint}
              >
                {recordingHotkey ? t.hotkeyRecording : hotkey}
              </button>
            </div>
            {hotkeyError && <p className="kn-err">{hotkeyError}</p>}
            {lockError && <p className="kn-err">{lockError}</p>}

            <button
              type="button"
              className={`kn-cta ${locked ? 'is-locked' : ''}`}
              onClick={toggleCleanLock}
            >
              {locked ? `${t.stopClean} (${blockedCount})` : t.startClean}
            </button>
          </div>
        ) : (
          <div className="kn-panel kn-focus-panel">
            <div className="kn-focus-clock">{formatMMSS(focusRemaining)}</div>
            <label className="kn-toggle-row">
              <span>{t.focusBreakMask}</span>
              <input
                type="checkbox"
                checked={breakMaskOn}
                onChange={(e) => setBreakMaskOn(e.target.checked)}
              />
            </label>
            <div className="kn-focus-btns">
              <button
                type="button"
                className="kn-cta"
                onClick={() => setFocusRunning((r) => !r)}
              >
                {focusRunning ? t.focusPause : t.focusStart}
              </button>
              <button
                type="button"
                className="kn-btn-ghost"
                onClick={() => {
                  setFocusRunning(false);
                  setFocusRemaining(25 * 60);
                }}
              >
                {t.focusReset}
              </button>
            </div>
          </div>
        )}
      </main>

      <footer className="kn-footer">
        <span>{platform?.backend ?? 'Win32 WH_KEYBOARD_LL'}</span>
      </footer>
    </div>
  );
};
