// Shared by content.js (on youtube.com) and blocked.html.
// Keep the rules in sync with ConvertTo-Entry in apply.ps1.

function ytgChannelKeyFromPath(pathname) {
  const parts = pathname.split('/').filter(Boolean);
  if (!parts.length) return null;
  const first = decodeURIComponent(parts[0]);
  if (first.startsWith('@')) return first.toLowerCase();
  const f = first.toLowerCase();
  if (f === 'channel' && parts[1]) return 'channel/' + parts[1];
  if ((f === 'c' || f === 'user') && parts[1]) return f + '/' + parts[1].toLowerCase();
  return null;
}

// Returns {type: 'video'|'playlist'|'channel', id} or null.
function ytgParseEntry(text) {
  let u;
  try {
    u = new URL(/^[a-z][a-z0-9+.-]*:\/\//i.test(text) ? text : 'https://' + text);
  } catch (e) {
    return null;
  }
  const host = u.hostname.toLowerCase();
  const parts = u.pathname.split('/').filter(Boolean);
  if (host === 'youtu.be') return parts[0] ? { type: 'video', id: parts[0] } : null;
  if (!(host === 'youtube.com' || host.endsWith('.youtube.com')) || !parts.length) return null;

  const first = parts[0].toLowerCase();
  const v = u.searchParams.get('v');
  const list = u.searchParams.get('list');
  if (first === 'watch') {
    if (v) return { type: 'video', id: v };
    if (list) return { type: 'playlist', id: list };
    return null;
  }
  if (['shorts', 'embed', 'live', 'v'].includes(first) && parts[1]) return { type: 'video', id: parts[1] };
  if (first === 'playlist') return list ? { type: 'playlist', id: list } : null;
  const ch = ytgChannelKeyFromPath(u.pathname);
  return ch ? { type: 'channel', id: ch } : null;
}

function ytgParseWhitelist(text) {
  const wl = { videos: new Set(), playlists: new Set(), channels: new Set(), entries: [], bad: [] };
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const m = line.match(/^(\S+)\s*(.*)$/);
    const entry = ytgParseEntry(m[1]);
    if (!entry) { wl.bad.push(line); continue; }
    entry.url = m[1];
    entry.label = m[2] || '';
    wl.entries.push(entry);
    ({ video: wl.videos, playlist: wl.playlists, channel: wl.channels })[entry.type].add(entry.id);
  }
  return wl;
}

// Decide what to do with a YouTube page URL.
// Returns {result: 'allow'} | {result: 'block'} | {result: 'check-channel', videoId}
function ytgDecide(url, wl) {
  const u = new URL(url);
  const parts = u.pathname.split('/').filter(Boolean);
  const first = (parts[0] || '').toLowerCase();
  const v = u.searchParams.get('v');
  const list = u.searchParams.get('list');

  if (first === 'watch') {
    if (!v) return { result: list && wl.playlists.has(list) ? 'allow' : 'block' };
    if (wl.videos.has(v)) return { result: 'allow' };
    if (list && wl.playlists.has(list)) return { result: 'allow' };
    if (wl.channels.size) return { result: 'check-channel', videoId: v };
    return { result: 'block' };
  }
  if (['shorts', 'embed', 'live'].includes(first)) {
    return { result: parts[1] && wl.videos.has(parts[1]) ? 'allow' : 'block' };
  }
  if (first === 'playlist') {
    return { result: list && wl.playlists.has(list) ? 'allow' : 'block' };
  }
  const ch = ytgChannelKeyFromPath(u.pathname);
  if (ch && wl.channels.has(ch)) {
    const sub = ch.startsWith('@') ? parts[1] : parts[2];
    return { result: (sub || '').toLowerCase() === 'shorts' ? 'block' : 'allow' };
  }
  return { result: 'block' };
}

if (typeof module !== 'undefined') {
  module.exports = { ytgParseEntry, ytgParseWhitelist, ytgDecide, ytgChannelKeyFromPath };
}
