# Classical Music Player

A Raycast extension that plays public-domain classical music — shuffled, or picked from a playlist.

## Commands

- **Play Random Classical Track** — shuffles the whole playlist and plays through it continuously.
- **Browse Playlist** — pick a track; it plays and then continues through the rest of the playlist in order.
- **Stop Playing** — stops playback.

## Music

22 public-domain recordings (Bach, Beethoven, Chopin, Handel, Mozart, Pachelbel, Schubert) from the Internet Archive, listed in `assets/tracks.json`. Each track downloads the first time it plays and is cached after that, so the first play of each needs an internet connection.

## Development

```
npm install
npm run dev   # loads the extension into Raycast for local testing
npm run build # type-checks and produces a distributable build
```

Playback runs through a small Swift helper (`assets/player.swift`) that registers with macOS Now Playing, so AirPods taps, media keys and Control Center can pause, resume and skip tracks. It's compiled with `swiftc` on first play, so it needs the Xcode Command Line Tools (`xcode-select --install`). macOS only.

## Troubleshooting

**Media keys don't pause or skip.** macOS turns media-key presses into commands with a service called `rcd`. Some people turn it off to stop the play key from opening Apple Music, but with it off the keys do nothing in any app. Check it, and turn it back on if it says `disabled`:

```sh
launchctl print-disabled gui/$(id -u) | grep rcd
launchctl enable gui/$(id -u)/com.apple.rcd
launchctl bootstrap gui/$(id -u) /System/Library/LaunchAgents/com.apple.rcd.plist
```

**Apple Music opens when I press play.** While the player is running, playing or paused, the play key goes to it. Once nothing is Now Playing (after Stop Playing, or when the queue ends), macOS may open Music instead. This is normal macOS behaviour. A small app like [noTunes](https://github.com/tombonez/noTunes) closes Music as soon as it opens, and the media keys keep working.

- **Built with Claude Code**
