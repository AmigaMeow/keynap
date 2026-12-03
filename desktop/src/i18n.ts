export type LangCode = 'en' | 'zh-CN' | 'zh-TW' | 'ja' | 'ko' | 'es' | 'fr' | 'de';

export interface CopyBundle {
  appName: string;
  tabClean: string;
  tabFocus: string;
  surfaceLabel: string;
  surfaceBlack: string;
  surfaceWhite: string;
  surfaceGray: string;
  durationLabel: string;
  unlimited: string;
  hotkeyLabel: string;
  hotkeyRecording: string;
  hotkeyHint: string;
  startClean: string;
  stopClean: string;
  focusStart: string;
  focusPause: string;
  focusReset: string;
  focusBreakMask: string;
  slideToUnlock: string;
  blockedKeys: string;
  mouseFreeHint: string;
  emergencyHint: string;
  langLabel: string;
}

const DICT: Record<LangCode, CopyBundle> = {
  en: {
    appName: 'Keynap',
    tabClean: 'Clean',
    tabFocus: 'Focus',
    surfaceLabel: 'Screen Surface',
    surfaceBlack: 'Black',
    surfaceWhite: 'White',
    surfaceGray: 'Gray',
    durationLabel: 'Duration',
    unlimited: 'Manual',
    hotkeyLabel: 'Quick Clean Hotkey',
    hotkeyRecording: 'Press shortcut…',
    hotkeyHint: 'Click to customize',
    startClean: 'Lock Keyboard & Clean',
    stopClean: 'Unlock Keyboard',
    focusStart: 'Start Focus',
    focusPause: 'Pause',
    focusReset: 'Reset',
    focusBreakMask: 'Lock screen during 5m break',
    slideToUnlock: 'Slide to unlock',
    blockedKeys: 'keys blocked',
    mouseFreeHint: 'Keyboard locked · Mouse stays active',
    emergencyHint: 'Emergency unlock: Ctrl+Alt+Shift+U',
    langLabel: 'Language',
  },
  'zh-CN': {
    appName: 'Keynap',
    tabClean: '清洁',
    tabFocus: '专注',
    surfaceLabel: '屏幕背景',
    surfaceBlack: '纯黑',
    surfaceWhite: '纯白',
    surfaceGray: '深灰',
    durationLabel: '定时',
    unlimited: '手动',
    hotkeyLabel: '一键清洁快捷键',
    hotkeyRecording: '请按下组合键…',
    hotkeyHint: '点击自定义',
    startClean: '锁定键盘并清洁',
    stopClean: '解锁键盘',
    focusStart: '开始专注',
    focusPause: '暂停',
    focusReset: '重置',
    focusBreakMask: '休息时开启黑屏遮罩',
    slideToUnlock: '向右滑动解锁',
    blockedKeys: '次按键已拦截',
    mouseFreeHint: '全键盘已底层锁定 · 鼠标保持自由可用',
    emergencyHint: '应急解锁：Ctrl+Alt+Shift+U',
    langLabel: '语言',
  },
  'zh-TW': {
    appName: 'Keynap',
    tabClean: '清潔',
    tabFocus: '專注',
    surfaceLabel: '螢幕背景',
    surfaceBlack: '純黑',
    surfaceWhite: '純白',
    surfaceGray: '深灰',
    durationLabel: '定時',
    unlimited: '手動',
    hotkeyLabel: '一鍵清潔快速鍵',
    hotkeyRecording: '請按下組合鍵…',
    hotkeyHint: '點擊自訂',
    startClean: '鎖定鍵盤並清潔',
    stopClean: '解鎖鍵盤',
    focusStart: '開始專注',
    focusPause: '暫停',
    focusReset: '重設',
    focusBreakMask: '休息時開啟黑屏遮罩',
    slideToUnlock: '向右滑動解鎖',
    blockedKeys: '次按鍵已攔截',
    mouseFreeHint: '全鍵盤已底層鎖定 · 滑鼠保持可用',
    emergencyHint: '應急解鎖：Ctrl+Alt+Shift+U',
    langLabel: '語言',
  },
  ja: {
    appName: 'Keynap',
    tabClean: '清掃',
    tabFocus: '集中',
    surfaceLabel: 'スクリーン',
    surfaceBlack: '黒',
    surfaceWhite: '白',
    surfaceGray: '灰',
    durationLabel: 'タイマー',
    unlimited: '手動',
    hotkeyLabel: '清掃ショートカット',
    hotkeyRecording: 'キーを押してください…',
    hotkeyHint: 'クリックして変更',
    startClean: 'キーボードをロック',
    stopClean: 'ロック解除',
    focusStart: '集中を開始',
    focusPause: '一時停止',
    focusReset: 'リセット',
    focusBreakMask: '休憩時に画面マスクを表示',
    slideToUnlock: 'スライドして解除',
    blockedKeys: 'キーをブロック',
    mouseFreeHint: 'キーボードロック中・マウスは有効',
    emergencyHint: '緊急解除: Ctrl+Alt+Shift+U',
    langLabel: '言語',
  },
  ko: {
    appName: 'Keynap',
    tabClean: '청소',
    tabFocus: '집중',
    surfaceLabel: '화면 배경',
    surfaceBlack: '검정',
    surfaceWhite: '흰색',
    surfaceGray: '회색',
    durationLabel: '시간',
    unlimited: '수동',
    hotkeyLabel: '청소 단축키',
    hotkeyRecording: '단축키를 누르세요…',
    hotkeyHint: '클릭하여 변경',
    startClean: '키보드 잠금 시작',
    stopClean: '잠금 해제',
    focusStart: '집중 시작',
    focusPause: '일시정지',
    focusReset: '초기화',
    focusBreakMask: '휴식 시 블랙 스크린 켜기',
    slideToUnlock: '밀어서 잠금 해제',
    blockedKeys: '회 입력 차단됨',
    mouseFreeHint: '키보드 잠금 중 · 마우스는 계속 활성',
    emergencyHint: '비상 해제: Ctrl+Alt+Shift+U',
    langLabel: '언어',
  },
  es: {
    appName: 'Keynap',
    tabClean: 'Limpiar',
    tabFocus: 'Enfoque',
    surfaceLabel: 'Pantalla',
    surfaceBlack: 'Negro',
    surfaceWhite: 'Blanco',
    surfaceGray: 'Gris',
    durationLabel: 'Duración',
    unlimited: 'Manual',
    hotkeyLabel: 'Atajo de limpieza',
    hotkeyRecording: 'Pulsa atajo…',
    hotkeyHint: 'Clic para cambiar',
    startClean: 'Bloquear teclado',
    stopClean: 'Desbloquear',
    focusStart: 'Iniciar enfoque',
    focusPause: 'Pausar',
    focusReset: 'Reiniciar',
    focusBreakMask: 'Máscara negra en descansos',
    slideToUnlock: 'Desliza para desbloquear',
    blockedKeys: 'teclas bloqueadas',
    mouseFreeHint: 'Teclado bloqueado · Ratón activo',
    emergencyHint: 'Emergencia: Ctrl+Alt+Shift+U',
    langLabel: 'Idioma',
  },
  fr: {
    appName: 'Keynap',
    tabClean: 'Nettoyer',
    tabFocus: 'Focus',
    surfaceLabel: 'Écran',
    surfaceBlack: 'Noir',
    surfaceWhite: 'Blanc',
    surfaceGray: 'Gris',
    durationLabel: 'Durée',
    unlimited: 'Manuel',
    hotkeyLabel: 'Raccourci nettoyage',
    hotkeyRecording: 'Appuyez…',
    hotkeyHint: 'Cliquer pour modifier',
    startClean: 'Verrouiller le clavier',
    stopClean: 'Déverrouiller',
    focusStart: 'Démarrer',
    focusPause: 'Pause',
    focusReset: 'Réinitialiser',
    focusBreakMask: 'Écran noir pendant la pause',
    slideToUnlock: 'Glisser pour débloquer',
    blockedKeys: 'touches bloquées',
    mouseFreeHint: 'Clavier verrouillé · Souris active',
    emergencyHint: 'Secours : Ctrl+Alt+Shift+U',
    langLabel: 'Langue',
  },
  de: {
    appName: 'Keynap',
    tabClean: 'Reinigen',
    tabFocus: 'Fokus',
    surfaceLabel: 'Bildschirm',
    surfaceBlack: 'Schwarz',
    surfaceWhite: 'Weiß',
    surfaceGray: 'Grau',
    durationLabel: 'Dauer',
    unlimited: 'Manuell',
    hotkeyLabel: 'Reinigungs-Shortcut',
    hotkeyRecording: 'Tasten drücken…',
    hotkeyHint: 'Zum Ändern klicken',
    startClean: 'Tastatur sperren',
    stopClean: 'Entsperren',
    focusStart: 'Fokus starten',
    focusPause: 'Pause',
    focusReset: 'Zurücksetzen',
    focusBreakMask: 'Schwarzer Bildschirm in Pausen',
    slideToUnlock: 'Zum Entsperren schieben',
    blockedKeys: 'Tasten blockiert',
    mouseFreeHint: 'Tastatur gesperrt · Maus bleibt frei',
    emergencyHint: 'Notfall: Ctrl+Alt+Shift+U',
    langLabel: 'Sprache',
  },
};

export const LANGUAGES: { code: LangCode; label: string }[] = [
  { code: 'en', label: 'English' },
  { code: 'zh-CN', label: '简体中文' },
  { code: 'zh-TW', label: '繁體中文' },
  { code: 'ja', label: '日本語' },
  { code: 'ko', label: '한국어' },
  { code: 'es', label: 'Español' },
  { code: 'fr', label: 'Français' },
  { code: 'de', label: 'Deutsch' },
];

export function detectSystemLanguage(): LangCode {
  const saved = localStorage.getItem('keynap_lang') as LangCode | null;
  if (saved && saved in DICT) return saved;
  const nav = (navigator.language || 'en').toLowerCase();
  if (nav.startsWith('zh-tw') || nav.startsWith('zh-hk') || nav.startsWith('zh-hant')) return 'zh-TW';
  if (nav.startsWith('zh')) return 'zh-CN';
  if (nav.startsWith('ja')) return 'ja';
  if (nav.startsWith('ko')) return 'ko';
  if (nav.startsWith('es')) return 'es';
  if (nav.startsWith('fr')) return 'fr';
  if (nav.startsWith('de')) return 'de';
  return 'en';
}

export function getCopy(lang: LangCode): CopyBundle {
  return DICT[lang] ?? DICT.en;
}
