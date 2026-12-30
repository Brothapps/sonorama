<p align="center"><img src="assets/icon.png" width="160" alt="Sonorama"></p>
<h1 align="center">Sonorama</h1>
<p align="center">The volume of each app, separately.</p>
<p align="center"><a href="README.ca.md">Català</a></p>

<p align="center"><a href="https://buy.stripe.com/eVq28qdPi7Mh9o56DX24000"><img src="assets/coffee.svg" width="236" alt="Buy us a coffee"></a></p>

<p align="center"><img src="assets/menu.png" width="440" alt="Apps as spheres, each with its own volume"></p>

A native app for the Mac menu bar. In Catalan, Spanish, English, French, German and Japanese: it follows the language of your Mac. You can pick another one in the app's Language menu.

## How it works

- Every app that is playing sound is a sphere: the louder, the bigger and redder.
- **Drag it** up or down to change its volume. **Click it** to mute it.
- Sonorama remembers the volume of each app.
- **Back to 100 %** ("Torna-ho tot al 100 %") leaves everything as if nothing had happened.

## Why it asks for permission

The first time you change a volume, macOS asks for permission to record system audio. Sonorama needs it to hear the app and play it again at the volume you want.

- It does not save or send any audio, and its only connection is this one: when you open it or come back to it, and every hour while it is open, it asks GitHub whether there is a new version, without sending anything about you, and you can turn that off in its menu.
- Apps you have not touched do not go through Sonorama.
- When you quit, everything sounds as it did before.

## Install

**[Download Sonorama](https://github.com/Brothapps/sonorama/releases/latest/download/Sonorama.dmg)**, open the file and drag Sonorama to Applications. It needs macOS 14.4 or later and works on Apple Silicon and Intel Macs. It is signed and checked by Apple.

### Build it yourself

It takes one command. It needs macOS 14.4 or later and the Swift tools (`xcode-select --install`).

```bash
git clone https://github.com/Brothapps/sonorama.git
cd sonorama
./build.sh          # creates dist/Sonorama.app
```

Then drag `dist/Sonorama.app` to Applications.

## Development

```bash
A=dist/Sonorama.app/Contents/MacOS/Sonorama
$A --selftest /tmp   # pretend apps, touches no sound
$A --list            # what it sees right now
```

The texts live in `Sources/*/Resources/<language>.lproj`. `python3 tools/strings.py` checks that no translation is missing.

## Related apps

- [Panorama](https://github.com/Brothapps/panorama): your disk as a world you can fly over
- [Cosmorama](https://github.com/Brothapps/cosmorama): frees what development tools leave behind
- [Diorama](https://github.com/Brothapps/diorama): a tidy Desktop in one click
- [Botview](https://github.com/Brothapps/botview): what your coding agents are doing

## Contributing

Issues and pull requests are welcome.

## License

[MIT](LICENSE)
