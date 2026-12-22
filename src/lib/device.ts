/* Browser-only helpers. Nothing here sends data anywhere. */

export const isStandalone = () =>
  matchMedia('(display-mode: standalone)').matches ||
  (navigator as { standalone?: boolean }).standalone === true;

export const isIos = () =>
  /iPad|iPhone|iPod/.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

/** Browsers inside other apps cannot install. Best effort: not every app says who it is. */
export const isInApp = () => /FBAN|FBAV|Instagram|WhatsApp|Line\/|; wv\)/.test(navigator.userAgent);

export interface InstallPrompt extends Event {
  prompt: () => Promise<unknown>;
}

let prompt: InstallPrompt | null = null;
const listeners = new Set<() => void>();
const set = (next: InstallPrompt | null) => {
  prompt = next;
  listeners.forEach((l) => l());
};

if (typeof window !== 'undefined') {
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    set(e as InstallPrompt);
  });
  window.addEventListener('appinstalled', () => set(null));
}

export const installPrompt = {
  subscribe(listener: () => void) {
    listeners.add(listener);
    return () => {
      listeners.delete(listener);
    };
  },
  get: () => prompt,
  async show() {
    const current = prompt;
    set(null);
    await current?.prompt();
  },
};

let holdUntil = 0;
/**
 * A file picker or share sheet she opened hides the page. Without this, "lock at once"
 * would lock the app before the chosen file arrives.
 */
export const holdLock = () => {
  holdUntil = Date.now() + 5 * 60_000;
};
export const lockHeld = () => Date.now() < holdUntil;
export const releaseLock = () => {
  holdUntil = 0;
};

export function download(name: string, text: string, type: string) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const link = document.createElement('a');
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}
