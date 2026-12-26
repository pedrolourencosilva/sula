# Clipboard history

Keeps the text and images you copy. Open it with `Super + V`.

It needs [cliphist](https://github.com/sentriz/cliphist) and wl-clipboard. Sula records what you copy, so there is nothing else to start.

## Keys

| Key | What it does |
|---|---|
| `Enter` | Copy |
| `Shift + Enter` | Copy and paste |
| `→` | Show the whole text or image |
| `Shift + Delete` | Delete the entry |

Right click an entry to pin it or delete it. **Clear all** deletes everything that is not pinned.

## What it keeps

It keeps the last 200 entries, on your computer, in `~/.local/state/sula`.

What a password manager marks as secret is left out. Not all of them mark it: browser extensions usually do not. To stop recording, turn off **Settings → General → Clipboard history**.
