# Kova 1.7: automatic updates

Kova can now keep itself up to date.

When the computer turns on, Kova checks GitHub for a newer version. If there is one, the monitor asks whether you want it:

- **Update** downloads it, shows a progress bar and restarts into the new version.
- **Later** goes straight to the home screen. Kova asks again the next time it starts.

Your settings and cartridges are kept. Every file is checked before anything is replaced, so if the download fails, you still have
the Kova you had. Without internet, Kova simply starts as usual.

**On 1.6 or older?** Those versions can't check for updates yet, so install this one by hand. Hold Ctrl+T to leave Kova, then run:

```
wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua
Installer
```

Type `reboot` when it is done. After that, updates come to you.

## On the website

The website now has separate pages for finding games, sharing them and getting Kova. Every game has its own page too, so you can
send someone a link to it.

Games with sexual or hateful content, strong swearing, self-harm or drugs can't be shared any more. The website says which line
is the problem, so an honest mistake is easy to fix. Ordinary game violence is fine.

All earlier changes are in [changelog.md](changelog.md).
