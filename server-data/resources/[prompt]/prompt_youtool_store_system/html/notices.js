/* YouTool's on-screen notices (instead of chat). Text is inserted with textContent. */
(function () {
  const notices = document.createElement('div');
  notices.className = 'yt-notices';
  document.body.appendChild(notices);

  function notice(kind, text) {
    const n = document.createElement('div');
    n.className = 'yt-notice yt-notice--' + (kind || 'info');
    n.textContent = text;
    notices.appendChild(n);
    requestAnimationFrame(function () { n.classList.add('is-visible'); });
    setTimeout(function () {
      n.classList.remove('is-visible');
      setTimeout(function () { n.remove(); }, 300);
    }, 7000);
  }

  window.addEventListener('message', function (event) {
    const d = event.data;
    if (d && d.action === 'notice' && typeof d.text === 'string') notice(d.kind, d.text);
  });
})();
