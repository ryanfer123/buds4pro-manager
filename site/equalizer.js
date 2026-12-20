// Visual samples only. No audio, Bluetooth or storage APIs.
(() => {
  const labels = ['63', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'];
  const presets = {
    bass: [5, 5, 4, 1, 0, 0, 0, 0, 0],
    vocal: [-3, -2, 0, 2, 4, 5, 3, 0, -1],
    high: [0, 0, 0, 0, 1, 2, 4, 5, 6],
    flat: Array(9).fill(0)
  };
  const plot = document.querySelector('.plot');
  const line = plot.querySelector('.curve');
  const fill = plot.querySelector('.fill');
  const buttons = document.querySelectorAll('[data-curve]');
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  let animation;
  let current = [...presets.bass];
  const bands = labels.map((label, i) => {
    const column = document.createElement('label');
    const gain = document.createElement('span');
    const frequency = document.createElement('span');
    frequency.textContent = label;
    const range = document.createElement('input');
    range.type = 'range';
    range.min = -10;
    range.max = 10;
    range.setAttribute('aria-label', label + (i < 4 ? ' hertz' : ' kilohertz'));
    range.addEventListener('input', () => {
      cancelAnimationFrame(animation);
      select(null);
      draw(bands.map(band => Number(band.range.value)));
    });
    column.append(gain, range, frequency);
    plot.append(column);
    return { range, gain };
  });

  function draw(values) {
    current = values;
    let path = '';
    for (const [i, { range, gain }] of bands.entries()) {
      const db = Math.round(values[i]);
      if (Number(range.value) !== db) range.value = db;
      gain.textContent = (db > 0 ? '+' : '') + db;
      range.setAttribute('aria-valuetext', db + ' decibels');
      const x = i * 100;
      const y = 100 - db * 10;
      path += i ? ' C' + (x - 55) + ' ' + (100 - Math.round(values[i - 1]) * 10) +
        ' ' + (x - 45) + ' ' + y + ' ' + x + ' ' + y : 'M0 ' + y;
    }
    line.setAttribute('d', path);
    fill.setAttribute('d', path + ' V200 H0 Z');
  }

  function select(name) {
    for (const b of buttons) b.setAttribute('aria-pressed', String(b.dataset.curve === name));
  }

  for (const b of buttons) {
    b.addEventListener('click', () => {
      cancelAnimationFrame(animation);
      const from = current;
      const target = presets[b.dataset.curve];
      select(b.dataset.curve);
      if (motion.matches) return draw(target);
      const start = performance.now();
      function frame(now) {
        const t = Math.min(1, Math.max(0, now - start) / 280);
        draw(from.map((v, i) => target[i] + (v - target[i]) * (1 - t) ** 3));
        if (t < 1) animation = requestAnimationFrame(frame);
      }
      animation = requestAnimationFrame(frame);
    });
  }
  draw(current);
  document.querySelector('#demo').hidden = false;
  document.querySelector('.demo-link').hidden = false;
})();
