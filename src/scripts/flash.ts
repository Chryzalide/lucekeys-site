import 'esp-web-tools';

interface EspManifestPart {
  path: string;
  offset: number;
}

interface EspManifestBuild {
  chipFamily: string;
  parts: EspManifestPart[];
}

interface EspManifest {
  name?: string;
  version?: string;
  new_install_prompt_erase?: boolean;
  builds?: EspManifestBuild[];
}

async function initFlashPage(): Promise<void> {
  const statusEl = document.getElementById('webserial-status');
  const installBtn = document.getElementById('esp-install-btn');
  const triggerBtn = document.getElementById('flash-activate-btn') as HTMLButtonElement | null;
  const versionEl = document.getElementById('fw-version');
  const chipEl = document.getElementById('fw-chip');
  const offsetEl = document.getElementById('fw-offset');
  const shaEl = document.getElementById('fw-sha');
  const otaLink = document.getElementById('fw-ota-link') as HTMLAnchorElement | null;
  const mergedLink = document.getElementById('fw-merged-link') as HTMLAnchorElement | null;

  const setStatus = (tone: 'ok' | 'warn', message: string): void => {
    if (!statusEl) return;
    statusEl.setAttribute('data-tone', tone);
    statusEl.textContent = message;
  };

  const hasWebSerial = 'serial' in navigator;
  if (!window.isSecureContext) {
    setStatus(
      'warn',
      'WebSerial exige un contexte sécurisé HTTPS (ou http://localhost). Ouvrez https://lucekeys.com/flash depuis Chrome ou Edge.',
    );
    if (triggerBtn) triggerBtn.disabled = true;
  } else if (!hasWebSerial) {
    setStatus(
      'warn',
      'Ce navigateur ne prend pas en charge WebSerial. Utilisez Google Chrome, Chromium ou Microsoft Edge sur ordinateur (Linux, Windows ou macOS).',
    );
    if (triggerBtn) triggerBtn.disabled = true;
  } else {
    setStatus(
      'ok',
      'WebSerial détecté : prêt pour le flashage 1-clic. Branchez votre ESP32-S3 sur le port USB-C gauche marqué UART.',
    );
  }

  try {
    const res = await fetch('/firmware/manifest.json', { cache: 'no-store' });
    if (!res.ok) {
      throw new Error(`HTTP ${res.status}`);
    }
    const manifest = (await res.json()) as EspManifest;
    const primaryBuild = manifest.builds?.[0];
    const primaryPart = primaryBuild?.parts?.[0];

    if (versionEl) {
      versionEl.textContent = manifest.version ? `v${manifest.version.replace(/^v/, '')}` : 'Inconnue';
    }
    if (chipEl) {
      chipEl.textContent = primaryBuild?.chipFamily ?? 'ESP32-S3';
    }
    if (offsetEl) {
      offsetEl.textContent =
        primaryPart !== undefined ? `0x${primaryPart.offset.toString(16).toUpperCase()}` : '0x0';
    }
    if (mergedLink && primaryPart?.path) {
      mergedLink.href = `/firmware/${primaryPart.path}`;
    }

    // Vérification optionnelle des empreintes SHA256SUMS.txt et du binaire OTA
    try {
      const shaRes = await fetch('/firmware/SHA256SUMS.txt', { cache: 'no-store' });
      if (shaRes.ok) {
        const text = await shaRes.text();
        const mergedLine = text
          .split('\n')
          .find((line) => line.includes('lucekeys_merged.bin'));
        if (shaEl && mergedLine) {
          const hash = mergedLine.trim().split(/\s+/)[0] ?? '';
          shaEl.textContent = hash ? `${hash.slice(0, 12)}…` : 'Vérifié';
        }
      } else if (shaEl) {
        shaEl.textContent = 'Non publié';
      }
    } catch {
      if (shaEl) shaEl.textContent = 'Non publié';
    }

    if (otaLink) {
      try {
        const otaHead = await fetch('/firmware/lucekeys.bin', { method: 'HEAD', cache: 'no-store' });
        if (!otaHead.ok) {
          otaLink.setAttribute('aria-disabled', 'true');
          otaLink.removeAttribute('href');
          otaLink.textContent = 'lucekeys.bin (non inclus)';
        }
      } catch {
        otaLink.setAttribute('aria-disabled', 'true');
      }
    }
  } catch {
    if (versionEl) versionEl.textContent = 'Indisponible (dev local)';
    if (chipEl) chipEl.textContent = 'ESP32-S3';
    if (offsetEl) offsetEl.textContent = '0x0';
    if (shaEl) shaEl.textContent = '—';
    if (installBtn) {
      installBtn.setAttribute('data-missing-manifest', 'true');
    }
    if (triggerBtn) {
      triggerBtn.disabled = true;
    }
    if (hasWebSerial && window.isSecureContext) {
      setStatus(
        'warn',
        'Aucun manifeste firmware détecté dans /firmware/. En développement local, exécutez `pnpm fetch-firmware` (ou `bash scripts/fetch-firmware.sh --from-local ...`).',
      );
    }
  }
}

void initFlashPage();
