'use strict';
(() => {
  const install = document.getElementById('install');
  const hint = document.getElementById('install-hint');
  const fullscreen = document.getElementById('fullscreen');
  const standalone = matchMedia('(display-mode: standalone)');
  const appFullscreen = matchMedia('(display-mode: fullscreen)');
  let pendingInstall = null;
  let installed = false;
  function updateInstall() {
    const appWindow = standalone.matches || appFullscreen.matches || navigator.standalone;
    install.hidden = !pendingInstall || appWindow || installed;
    if (appWindow) hint.textContent = '';
    else if (installed) hint.textContent = 'Installed. Open Stiletto from your home screen or apps to play in its own window.';
    else if (!window.isSecureContext) hint.textContent = 'Use Fullscreen to hide the address bar here. App installation needs an HTTPS address.';
    else if (pendingInstall) hint.textContent = 'Install to open Stiletto in its own window without the address bar.';
    else hint.textContent = 'To open in its own window, choose Install app or Add to Home screen in your browser menu when available.';
    hint.hidden = !hint.textContent;
  }
  window.addEventListener('beforeinstallprompt', event => {
    event.preventDefault();
    pendingInstall = event;
    updateInstall();
  });
  window.addEventListener('appinstalled', () => {
    installed = true;
    pendingInstall = null;
    updateInstall();
  });
  install.addEventListener('click', async () => {
    if (!pendingInstall) return;
    const prompt = pendingInstall;
    pendingInstall = null;
    install.hidden = true;
    try {
      await prompt.prompt();
      await prompt.userChoice;
      updateInstall();
    } catch (_) {
      hint.textContent = 'Use your browser menu to install the app.';
      hint.hidden = false;
    }
  });
  standalone.addEventListener('change', updateInstall);
  appFullscreen.addEventListener('change', updateInstall);
  fullscreen.hidden = !document.fullscreenEnabled;
  fullscreen.addEventListener('click', async () => {
    try {
      if (document.fullscreenElement) await document.exitFullscreen();
      else await document.documentElement.requestFullscreen();
    } catch (_) {
      hint.textContent = 'Your browser could not enter fullscreen. Try opening this page directly in Chrome.';
      hint.hidden = false;
    }
  });
  document.addEventListener('fullscreenchange', () => {
    fullscreen.textContent = document.fullscreenElement ? 'Exit fullscreen' : 'Fullscreen';
  });
  updateInstall();
})();
