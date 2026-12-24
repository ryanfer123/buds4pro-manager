import { matchesRelease } from './verify.mjs';

const preview = document.querySelector('.preview');
const appearance = preview.querySelector('.appearance');
appearance.hidden = false;
const modes = appearance.querySelectorAll('button');
for (const mode of modes) {
  mode.addEventListener('click', () => {
    preview.classList.toggle('light', mode === modes[0]);
    for (const option of modes) option.setAttribute('aria-pressed', String(option === mode));
  });
}

const topics = document.querySelectorAll('details[name="tour"]');
for (const topic of topics) {
  topic.addEventListener('toggle', () => {
    if (!topic.open) return;
    for (const other of topics) if (other !== topic) other.open = false;
    for (const shot of document.querySelectorAll('[data-shot]')) {
      shot.hidden = shot.dataset.shot !== topic.dataset.image;
    }
  });
}

const selector = document.querySelector('.selector');
const models = selector.querySelectorAll('button');
const photos = document.querySelectorAll('.model-art img');
const specs = document.querySelectorAll('.spec');
function selectModel(index) {
  models.forEach((button, i) => {
    button.setAttribute('aria-pressed', String(i === index));
    photos[i].hidden = specs[i].hidden = i !== index;
  });
}
models.forEach((button, i) => button.addEventListener('click', () => selectModel(i)));
selectModel(0);
selector.hidden = false;

const fileInput = document.querySelector('#local-file');
const result = document.querySelector('#result');
const digest = document.querySelector('#digest');
if (window.crypto?.subtle) {
  document.querySelector('#checker').hidden = false;
  fileInput.addEventListener('change', async () => {
    const file = fileInput.files[0];
    result.textContent = '';
    if (!file) return;
    const mismatch = 'This file does not match MyBuds 1.4.1. Leave it closed and download the DMG again.';
    result.textContent = 'Checking…';
    try {
      const matches = await matchesRelease(file, Number(digest.dataset.bytes), digest.textContent);
      if (file !== fileInput.files[0]) return;
      result.textContent = matches ? 'Checksum matches the MyBuds 1.4.1 release.' : mismatch;
    } catch {
      if (file === fileInput.files[0]) result.textContent = 'Couldn’t read this file. Choose the DMG again.';
    }
  });
}

if ('IntersectionObserver' in window && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
  const once = new IntersectionObserver(entries => {
    for (const entry of entries) {
      if (!entry.isIntersecting) continue;
      entry.target.classList.add('revealed');
      once.unobserve(entry.target);
    }
  }, { threshold: 0.12 });
  document.querySelectorAll('.stage,.demo-title,.console,.model-art,.model-info,.install-grid').forEach(item => once.observe(item));
}

// A non-modal invitation. Direct links to installation and other sections stay clear.
const invite = document.querySelector('#invite');
const contribute = document.querySelector('#contribute');
if (typeof invite.showPopover === 'function') {
  const key = 'mybuds.contributor-invite.v1';
  let seen = false;
  try { seen = localStorage.getItem(key) === 'seen'; } catch {}
  invite.hidden = false;
  function showInvite() {
    seen = true;
    invite.showPopover();
    try { localStorage.setItem(key, 'seen'); } catch {}
  }
  contribute.setAttribute('aria-controls', invite.id);
  contribute.addEventListener('click', event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    showInvite();
    invite.querySelector('button').focus({ preventScroll: true });
  });
  invite.addEventListener('toggle', () => {
    contribute.setAttribute('aria-expanded', String(invite.matches(':popover-open')));
  });
  if (!seen && !location.hash) {
    setTimeout(() => {
      if (seen || document.hidden || location.hash || document.activeElement !== document.body) return;
      // On short phone screens, wait for the download button to scroll clear.
      function offerWhenClear() {
        if (seen || location.hash) return;
        if (innerWidth <= 760 && document.querySelector('.actions').getBoundingClientRect().bottom > innerHeight - 255) {
          window.addEventListener('scroll', offerWhenClear, { once: true, passive: true });
          return;
        }
        if (document.activeElement === document.body) showInvite();
      }
      offerWhenClear();
    }, 3000);
  }
}
