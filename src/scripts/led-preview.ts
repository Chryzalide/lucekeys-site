interface LedPreset {
  readonly id: 'startone' | 'yamaha' | 'acoustic';
  readonly summary: string;
  readonly ledMap: ReadonlyArray<{ index: number; state: 'lh' | 'rh' | 'ok' }>;
  readonly keyMap: ReadonlyArray<{ index: number; state: 'lh' | 'rh' | 'ok' }>;
}

const PRESETS: Record<LedPreset['id'], LedPreset> = {
  startone: {
    id: 'startone',
    summary:
      'Startone MK-300 (61 touches, ~122 LEDs) : Smart Fit adapte automatiquement les partitions 88 touches sans modifier le fichier source.',
    ledMap: [
      { index: 3, state: 'lh' },
      { index: 4, state: 'lh' },
      { index: 7, state: 'lh' },
      { index: 13, state: 'ok' },
      { index: 14, state: 'ok' },
      { index: 17, state: 'rh' },
      { index: 20, state: 'rh' },
    ],
    keyMap: [
      { index: 2, state: 'lh' },
      { index: 4, state: 'lh' },
      { index: 7, state: 'ok' },
      { index: 9, state: 'rh' },
      { index: 11, state: 'rh' },
    ],
  },
  yamaha: {
    id: 'yamaha',
    summary:
      'Yamaha Arius (88 touches, ~176 LEDs) : calibration en 2 clics et interface Mode Zen simplifiée (cibles tactiles >= 48 px, sans jargon).',
    ledMap: [
      { index: 1, state: 'lh' },
      { index: 5, state: 'lh' },
      { index: 8, state: 'lh' },
      { index: 14, state: 'rh' },
      { index: 15, state: 'rh' },
      { index: 18, state: 'ok' },
      { index: 22, state: 'rh' },
    ],
    keyMap: [
      { index: 0, state: 'lh' },
      { index: 3, state: 'lh' },
      { index: 8, state: 'rh' },
      { index: 10, state: 'ok' },
      { index: 12, state: 'rh' },
    ],
  },
  acoustic: {
    id: 'acoustic',
    summary:
      'Piano acoustique (droit ou à queue) + Safari iPadOS : le Mode 3 Micro V1 (disponible sur app.lucekeys.com) suit vos accords en 40–80 ms sans câble MIDI, avec pose LED non abrasive.',
    ledMap: [
      { index: 4, state: 'ok' },
      { index: 8, state: 'ok' },
      { index: 11, state: 'lh' },
      { index: 15, state: 'rh' },
      { index: 16, state: 'rh' },
      { index: 19, state: 'ok' },
    ],
    keyMap: [
      { index: 2, state: 'ok' },
      { index: 5, state: 'ok' },
      { index: 6, state: 'lh' },
      { index: 9, state: 'rh' },
      { index: 11, state: 'ok' },
    ],
  },
};

function initLedDemo(): void {
  const container = document.querySelector<HTMLElement>('[data-led-demo]');
  if (!container) return;

  const buttons = container.querySelectorAll<HTMLButtonElement>('[data-preset]');
  const leds = container.querySelectorAll<HTMLElement>('.led-dot');
  const keys = container.querySelectorAll<HTMLElement>('.piano-key-w');
  const caption = container.querySelector<HTMLElement>('[data-led-caption]');

  const applyPreset = (id: LedPreset['id']): void => {
    const preset = PRESETS[id];
    for (const btn of buttons) {
      btn.setAttribute('aria-pressed', String(btn.dataset.preset === id));
    }
    for (const led of leds) {
      led.removeAttribute('data-state');
    }
    for (const key of keys) {
      key.removeAttribute('data-lit');
    }
    for (const item of preset.ledMap) {
      leds[item.index]?.setAttribute('data-state', item.state);
    }
    for (const item of preset.keyMap) {
      keys[item.index]?.setAttribute('data-lit', item.state);
    }
    if (caption) {
      caption.textContent = preset.summary;
    }
  };

  for (const btn of buttons) {
    btn.addEventListener('click', () => {
      const id = btn.dataset.preset as LedPreset['id'] | undefined;
      if (id && id in PRESETS) {
        applyPreset(id);
      }
    });
  }

  applyPreset('startone');
}

initLedDemo();
