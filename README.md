# Classical Music Player

A Raycast extension that plays public-domain classical music — shuffled, or picked from a playlist.

## Commands

- **Play Random Classical Track** — shuffles the whole playlist and plays through it continuously.
- **Browse Playlist** — pick a track; it plays and then continues through the rest of the playlist in order.
- **Stop Playing** — stops playback.

## Music

22 recordings (Bach, Beethoven, Chopin, Handel, Mozart, Pachelbel, Schubert) bundled in `assets/audio/`.

## Development

```
npm install
npm run dev   # loads the extension into Raycast for local testing
npm run build # type-checks and produces a distributable build
```

Playback runs through a small Swift helper (`assets/player.swift`) that registers with macOS Now Playing, so AirPods taps, media keys and Control Center can pause, resume and skip tracks. It's compiled with `swiftc` on first play, so it needs the Xcode Command Line Tools (`xcode-select --install`). macOS only.

- **Built with Claude Code**
