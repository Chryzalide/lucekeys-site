// Polyfill Popover chargé uniquement si le support natif est absent
if (!Object.hasOwn(HTMLElement.prototype, 'popover')) {
  void import('@oddbird/popover-polyfill');
}

function initResponsiveHeader(): void {
  const header = document.querySelector<HTMLElement>('.site-header');
  const inner = header?.querySelector<HTMLElement>('.header-inner');
  const menu = document.getElementById('site-menu');
  if (!header || !inner || !menu) return;

  let lastMeasuredWidth = 0;

  const updateLayout = (force = false): void => {
    const isCurrentlyWide = header.classList.contains('is-wide');
    const currentWidth = header.getBoundingClientRect().width;

    // En mode replié, ne re-mesurer que si le conteneur s'élargit (évite les oscillations)
    if (!force && !isCurrentlyWide && currentWidth <= lastMeasuredWidth) {
      return;
    }
    lastMeasuredWidth = currentWidth;

    const wasOpen = !isCurrentlyWide && menu.matches(':popover-open');

    header.classList.add('is-measuring', 'is-wide');
    const fitsInline = inner.scrollWidth <= inner.clientWidth;

    if (fitsInline) {
      menu.removeAttribute('popover');
    } else {
      header.classList.remove('is-wide');
      menu.setAttribute('popover', 'auto');
      if (wasOpen && typeof menu.showPopover === 'function') {
        try {
          menu.showPopover();
        } catch {
          // Ignore si déjà ouvert ou état transitoire
        }
      }
    }

    requestAnimationFrame(() => {
      header.classList.remove('is-measuring');
    });
  };

  if (typeof ResizeObserver === 'function') {
    const observer = new ResizeObserver(() => updateLayout(false));
    observer.observe(header);
    observer.observe(menu);
  } else {
    window.addEventListener('resize', () => updateLayout(false));
  }

  menu.addEventListener('click', (event) => {
    const target = event.target;
    if (!(target instanceof HTMLAnchorElement)) return;
    if (!header.classList.contains('is-wide') && menu.matches(':popover-open')) {
      if (typeof menu.hidePopover === 'function') {
        menu.hidePopover();
      }
    }
  });

  updateLayout(true);
}

initResponsiveHeader();
