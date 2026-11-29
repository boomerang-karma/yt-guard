(async () => {
  const from = new URLSearchParams(location.search).get('from');
  if (from) document.getElementById('from').textContent = 'Blocked: ' + from;

  let text = '';
  try {
    const r = await fetch('whitelist.txt', { cache: 'no-store' });
    if (r.ok) text = await r.text();
  } catch (e) { /* empty list */ }

  const wl = ytgParseWhitelist(text);
  const list = document.getElementById('list');
  const kinds = { video: 'Video', playlist: 'Playlist', channel: 'Channel' };

  for (const e of wl.entries) {
    const li = document.createElement('li');
    const tag = document.createElement('span');
    tag.className = 'tag';
    tag.textContent = kinds[e.type];
    const a = document.createElement('a');
    a.href = /^https?:\/\//i.test(e.url) ? e.url : 'https://' + e.url;
    a.textContent = e.label || e.url;
    li.append(tag, a);
    list.append(li);
  }
  document.getElementById('empty').hidden = wl.entries.length > 0;
})();
