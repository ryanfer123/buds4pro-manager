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

const models = document.querySelector('#models');
function openCompatibility() {
  if (location.hash === '#models') models.open = true;
}
openCompatibility();
window.addEventListener('hashchange', openCompatibility);
document.querySelector('a[href="#models"]').addEventListener('click', () => { models.open = true; });
