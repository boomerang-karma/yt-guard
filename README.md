# YT Guard: YouTube whitelist for Windows

Blocks all of YouTube (home feed, search, Shorts, recommendations, random channels).
Only the URLs you put in **`whitelist.txt`** are allowed.

It works in two layers, and you should set up both:

| Layer | What it does | Why you need it |
|---|---|---|
| **Browser policy** (`apply.cmd`) | Chrome, Edge and Brave block `youtube.com` except your whitelist. Incognito/InPrivate, Guest mode and new profiles are turned off. | Needs Administrator rights to undo, so you can't switch it off on impulse. |
| **YT Guard extension** (`extension\`) | Checks every page change inside YouTube, hides the "Up next" sidebar, end screens, autoplay, Shorts shelves and the search box. | YouTube is a single-page app. Clicking a recommended video doesn't load a new page, so the browser policy never sees it. The extension catches it. |

## One-time setup

1. Copy this whole folder to a fixed place, for example `C:\YTGuard`.
   Don't move it afterwards, because the browser loads the extension from there.
2. Edit `whitelist.txt` and add your URLs (examples are inside the file).
3. Double-click **`apply.cmd`** and click **Yes** on the Administrator prompt.
4. Load the extension in each browser you use:
   - Chrome: open `chrome://extensions`, turn on **Developer mode** (top right), click **Load unpacked**, and pick `C:\YTGuard\extension`.
   - Edge: same steps at `edge://extensions` (the Developer mode toggle is on the left).
5. Fully close and reopen the browser.
6. Optional, stricter: block the extensions page too, so the extension can't be disabled or Developer mode turned off. Open a Command Prompt in the folder and run:
   ```
   apply.cmd -Lock
   ```

## Changing the whitelist later

1. Edit `whitelist.txt`.
2. Run `apply.cmd` again (or `apply.cmd -Lock` if you use the lock).
3. Restart the browser.

The extra step is on purpose: getting to new content should take a little effort.

## What a whitelist entry allows

| You add | Allowed | Still blocked |
|---|---|---|
| A video (`watch?v=`, `youtu.be/`, `shorts/`, `live/`) | That one video | Everything around it |
| A playlist (`playlist?list=`) | The playlist page and every video played from it | The same videos opened outside the playlist |
| A channel (`youtube.com/@handle`) | The channel's pages and its videos | The channel's Shorts tab |

**Note on channel videos:** if you click a channel's video from inside YouTube, the extension checks the uploader and allows it. If you open that video directly (pasted link, new tab, refresh), the browser policy blocks it, because a policy can't tell who uploaded a video. To open a channel video directly, add that video's URL to the list as well.

## Undo everything

Double-click **`remove.cmd`**, then remove the extension from `chrome://extensions` (run `apply.cmd` without `-Lock` first if you locked it).

## Limits (be honest with yourself)

- Firefox, Opera and other browsers aren't covered. Uninstall them, or add them to the setup yourself.
- The YouTube desktop app, phone and smart TV aren't affected.
- Anyone with the Administrator password can undo this. For stronger self-control, use a standard (non-admin) Windows account day to day and let someone else hold the admin password.
- `apply.cmd` replaces any `URLBlocklist`/`URLAllowlist` policies already set for these browsers.

## Check that it works

- Open `chrome://policy` (or `edge://policy`). You should see `URLBlocklist` and `URLAllowlist` with your entries.
- `youtube.com` should show "blocked by your administrator".
- A whitelisted video should play with no sidebar. Clicking anything else should take you to the YT Guard "Not on your list" page.
- To preview the generated rules without changing anything:
  `powershell -ExecutionPolicy Bypass -File apply.ps1 -DryRun`
