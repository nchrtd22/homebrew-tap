# nchrtd22 Homebrew Tap

Personal Homebrew tap of Linux casks — managed installs for apps that ship only as AppImages or debs. Each cask provides full desktop integration, and versions are kept current by an automated weekly check.

## Usage

```bash
brew install --cask nchrtd22/tap/<cask>
```

Homebrew adds the tap automatically on first install, or you can add it up front:

```bash
brew tap nchrtd22/homebrew-tap
```

## Casks

| Cask | What it installs |
|-------|------------------|
| `filen` | Filen — end-to-end encrypted cloud storage client |
| `neo` | NEO — distraction-free word processor for writers |
| `noson-linux` | Noson — SONOS system controller (also installs `noson-cli`) |
| `qualcoder` | QualCoder — qualitative data analysis for text, images, audio, video |
| `twos` | Twos — notes and journaling desktop app |
| `vibe-desktop` | Mistral Vibe — desktop client for Mistral AI |

## Formulae

| Formula | What it installs |
|---------|------------------|
| `luciole` | Luciole — native Wayland file manager, built from source (C++23, Wayland/EGL) |

Install with `brew install nchrtd22/tap/luciole` (formulae don't use the `--cask` flag), then run it from the terminal with `luciole`.

Launcher integration differs between casks and formulae:

- **Casks** install `.desktop` entries and icons directly into `~/.local/share` — visible in GNOME and Compass immediately after install.
- **Formulae** install into Homebrew's own prefix (`/home/linuxbrew/.linuxbrew/share`). Compass searches that prefix by design (hardcoded in the Compass binary and granted in its Flatpak permissions), so formula apps appear in Compass automatically — no config needed. GNOME's app grid and D-Bus activation only search the standard XDG dirs, so for those they need a one-time per-machine step: symlink the `.desktop`/`.service` files into `~/.local/share` (recommended — survives upgrades and reinstalls), or add the prefix to `XDG_DATA_DIRS` via `~/.config/environment.d/`.

## Notes

- **Requirements:** [Homebrew](https://brew.sh) on Linux (x86_64)
- **Updates:** a GitHub Actions workflow checks for new releases weekly and opens bump PRs — pick them up with `brew update && brew upgrade`
- **Desktop integration:** casks place `.desktop` entries in `~/.local/share/applications` (visible in GNOME + Compass); formulae are picked up by Compass automatically (it searches the Homebrew prefix) — GNOME app grid and D-Bus need the one-time step described under Formulae
- Inspired by and based on https://github.com/agammemnon/homebrew-tap
