async function copyText(text: string): Promise<boolean> {
  if (navigator.clipboard && window.isSecureContext) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch {
      // Fall back to the older copy method below if needed
    }
  }

  const textarea = document.createElement('textarea');
  textarea.value = text;
  textarea.setAttribute('readonly', '');
  textarea.style.position = 'fixed';
  textarea.style.opacity = '0';
  document.body.appendChild(textarea);
  textarea.select();

  let ok = false;
  try {
    ok = document.execCommand('copy');
  } finally {
    document.body.removeChild(textarea);
  }
  return ok;
}

const resetTimers = new WeakMap<HTMLElement, number>();

async function handleCopyClick(btn: HTMLElement): Promise<void> {
  const tags = btn.dataset.tags ?? '';
  if (!tags) return;

  const ok = await copyText(tags);
  if (!ok) return;

  const icon = btn.querySelector('i');
  const label = btn.querySelector('.js-copy-tags-label');

  if (icon) {
    icon.classList.remove('fa-copy');
    icon.classList.add('fa-check');
  }
  if (label) {
    label.textContent = 'Copied!';
  }
  btn.classList.add('is-copied');

  const prevTimer = resetTimers.get(btn);
  if (prevTimer !== undefined) {
    window.clearTimeout(prevTimer);
  }

  const timer = window.setTimeout(() => {
    if (icon) {
      icon.classList.remove('fa-check');
      icon.classList.add('fa-copy');
    }
    if (label) {
      label.textContent = 'Copy';
    }
    btn.classList.remove('is-copied');
    resetTimers.delete(btn);
  }, 1500);

  resetTimers.set(btn, timer);
}

export function setupCopyTags(): void {
  document.addEventListener('click', (event) => {
    const target = event.target;
    if (!(target instanceof Element)) return;

    const btn = target.closest<HTMLElement>('.js-copy-tags');
    if (!btn) return;

    event.preventDefault();
    void handleCopyClick(btn);
  });

  document.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;

    const target = event.target;
    if (!(target instanceof Element)) return;

    const btn = target.closest<HTMLElement>('.js-copy-tags');
    if (!btn) return;

    event.preventDefault();
    void handleCopyClick(btn);
  });
}