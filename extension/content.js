// YT Guard content script. Runs on every youtube.com page and re-checks the
// URL on every in-page navigation (YouTube is a single-page app, so clicking
// a recommended video never triggers a real page load that policies can see).

(() => {
  const BLOCK_PAGE = chrome.runtime.getURL('blocked.html');
  const root = document.documentElement;
  let wl = null;
  let lastChecked = '';
  const channelCache = new Map(); // videoId -> Set of channel keys

  // Hide the page until the whitelist is loaded and the URL is checked.
  root.classList.add('ytg-pending');

  function setPending(on) {
    root.classList.toggle('ytg-pending', on);
  }

  // While pending, keep any video paused so nothing plays before the verdict.
  setInterval(() => {
    if (root.classList.contains('ytg-pending')) {
      document.querySelectorAll('video').forEach((v) => { if (!v.paused) v.pause(); });
    }
  }, 200);

  function block() {
    const target = BLOCK_PAGE + '?from=' + encodeURIComponent(location.href);
    location.replace(target);
  }

  async function channelKeysFor(videoId) {
    if (channelCache.has(videoId)) return channelCache.get(videoId);
    const keys = new Set();

    // 1) oEmbed: same-origin request to youtube.com, returns the uploader's URL.
    try {
      const r = await fetch(
        '/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + videoId),
        { credentials: 'omit' }
      );
      if (r.ok) {
        const j = await r.json();
        if (j.author_url) {
          const k = ytgChannelKeyFromPath(new URL(j.author_url).pathname);
          if (k) keys.add(k);
        }
      }
    } catch (e) { /* fall through to the page itself */ }

    // 2) The owner link on the watch page (only once the page shows this video).
    for (let i = 0; i < 40; i++) {
      const flexy = document.querySelector('ytd-watch-flexy');
      if (flexy && flexy.getAttribute('video-id') === videoId) {
        const a = flexy.querySelector('ytd-video-owner-renderer a[href]');
        if (a) {
          const k = ytgChannelKeyFromPath(new URL(a.href).pathname);
          if (k) keys.add(k);
          break;
        }
      }
      if (keys.size) break; // oEmbed already answered; don't wait on the page
      await new Promise((res) => setTimeout(res, 250));
    }

    if (keys.size) channelCache.set(videoId, keys);
    return keys;
  }

  async function verifyChannel(videoId, href) {
    const keys = await channelKeysFor(videoId);
    if (location.href !== href) return; // user already moved on; next check handles it
    for (const k of keys) {
      if (wl.channels.has(k)) { setPending(false); return; }
    }
    block();
  }

  function check() {
    if (!wl) return;
    const href = location.href;
    if (href === lastChecked) return;
    lastChecked = href;

    const d = ytgDecide(href, wl);
    if (d.result === 'allow') { setPending(false); return; }
    if (d.result === 'block') { setPending(true); block(); return; }
    setPending(true);
    verifyChannel(d.videoId, href);
  }

  // YouTube's own navigation events + a polling fallback.
  window.addEventListener('yt-navigate-start', () => { lastChecked = ''; setPending(true); });
  window.addEventListener('yt-navigate-finish', check);
  window.addEventListener('popstate', check);
  setInterval(check, 400);

  fetch(chrome.runtime.getURL('whitelist.txt'), { cache: 'no-store' })
    .then((r) => (r.ok ? r.text() : ''))
    .catch(() => '')
    .then((text) => {
      wl = ytgParseWhitelist(text);
      check();
    });
})();
