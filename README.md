# Signet

**One click back to your work.**
Signet follows your work across apps and tabs on its own. After a break, a call or a meeting, it shows
where you left off — your note, a short summary, exactly what will reopen — and a button brings it all back.
For macOS 14+. Native (Swift, SwiftUI), **free and open source** (MIT). Everything stays on your Mac.

**[Download Signet](https://github.com/Lightmaster00/signet/releases/latest/download/Signet.dmg)** · [All releases](https://github.com/Lightmaster00/signet/releases)

![Icon](Branding/icon-256.png)

## Features

- **Follows your work by itself**: apps, window titles, documents and browser tabs (Safari, Chrome, Arc,
  Brave, Edge, Vivaldi), grouped into threads that end when you step away, lock the screen, sleep or take a call.
  Nothing to create, tag or start.
- **Smart Return**: when you come back, a card shows where you left off and *Return to where you were*
  reopens the apps, pages and documents you choose. ⌥⌘R shows it any time.
- **Leave yourself one line** (⌥⌘B) before you get pulled away; lines starting with `- ` become tasks.
- **Waiting on you**: Claude Code sessions that finished their turn or are blocked on an approval,
  and your open tasks, in one list.
- **Private by design**: history kept 7 days in `~/Library/Application Support/Signet`, never uploaded;
  password managers excluded by default, add any app; pause at any time; forget everything in one click.

Permissions: *Accessibility* (window titles, open documents) and, the first time, *Automation* for each
browser (current tab's address).

## Development

```bash
./build.sh install   # build, install /Applications/Signet.app and relaunch
./build.sh test      # automated tests
./build.sh dmg       # build/Signet.dmg
./build.sh setup-signing   # once: lets GitHub sign and publish releases by itself
```

## License

MIT
