# frozen_string_literal: true

# Zatrikion — GNOME chess app (https://github.com/nchrtd22/zatrikion)
#
# Why a formula and not a cask: upstream ships only source — the AppImage,
# deb and RPM CI jobs were dropped in v0.2.1. This formula builds from the
# GitHub source tarball using upstream's own Makefile (make mo + make install).
#
# Runtime design:
#  - Upstream's Makefile generates bin/zatrikion as a shell wrapper that sets
#    PYTHONPATH to <prefix>/share/zatrikion and execs `python3 -m zatrikion`.
#    We patch the wrapper to use Homebrew's python@3.15 explicitly, so the
#    pygobject3/py3cairo bindings are always found regardless of PATH.
#  - python-chess is not packaged by Homebrew, so the pinned wheel is
#    vendored as a resource and extracted into share/zatrikion (on PYTHONPATH).
#    Same pin as packaging/fetch-chess.sh in the source repo.
#  - All GTK/libadwaita/librsvg/libsecret libraries come from homebrew-core.
#    Homebrew's superenv bakes their RPATHs at build time.
#
# Desktop integration: Homebrew sandboxes post_install, so the formula cannot
# write to ~/.local/share. After install/upgrade, copy the desktop file and
# icon manually (see caveats) — the same workflow used for the other
# formula-based apps in this tap (e.g. Luciole).
class Zatrikion < Formula
  desc "Play on Lichess and review your games with Stockfish"
  homepage "https://github.com/nchrtd22/zatrikion"
  url "https://github.com/nchrtd22/zatrikion/archive/refs/tags/v0.2.1.tar.gz"
  sha256 "2411ae53e54a57abe89890809a8b454b2d6f16e11d8ea87ce3522c84059c31ff"
  license "GPL-3.0-or-later"
  head "https://github.com/nchrtd22/zatrikion.git", branch: "main"

  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on "gettext" => :build
  depends_on "adwaita-icon-theme"
  depends_on "gsettings-desktop-schemas"
  depends_on "gstreamer"
  depends_on "gtk4"
  depends_on "libadwaita"
  depends_on "librsvg"
  depends_on "libsecret"
  depends_on "pygobject3"
  depends_on "python@3.15"
  depends_on "stockfish"

  # python-chess 2.0.0 — not in homebrew-core. Pinned wheel, GPL-3.0-or-later.
  resource "chess" do
    url "https://files.pythonhosted.org/packages/bf/9f/21f94e62f427b3861cff277841239756a067fe6e6877abf7b3a17b9a1146/chess-2.0.0-py3-none-any.whl"
    sha256 "9380ec671a1a3234cbbded1605381f5e7ff3a975fdf276b28bff1faa73c65033"
  end

  def install
    python = formula_opt_bin("python@3.15")/"python3"

    # Compile translations, then install app files, wrapper script,
    # desktop file and icon via upstream's Makefile.
    system "make", "mo"
    system "make", "install", "PREFIX=#{prefix}"

    # Vendor python-chess into the app dir. The wrapper puts this dir
    # on PYTHONPATH, so `import chess` resolves here.
    resource("chess").stage do
      system python, "-m", "zipfile", "-e", "chess-2.0.0-py3-none-any.whl",
             prefix/"share/zatrikion"
    end

    # Point the wrapper at Homebrew's python3 (which has pygobject3 and
    # py3cairo installed), not whatever python3 is first on PATH.
    inreplace bin/"zatrikion", "exec python3", "exec #{python}"
  end

  def caveats
    <<~EOS
      Run Zatrikion with: zatrikion

      To appear in your application launcher, copy the desktop file and icon
      (Homebrew sandboxes post_install, so the formula cannot do this for you):

        mkdir -p ~/.local/share/applications ~/.local/share/icons/hicolor/scalable/apps
        sed 's|^Exec=zatrikion$|Exec=#{HOMEBREW_PREFIX}/bin/zatrikion|' \
            #{prefix}/share/applications/gr.brownbear.Zatrikion.desktop \
            > ~/.local/share/applications/gr.brownbear.Zatrikion.desktop
        cp #{prefix}/share/icons/hicolor/scalable/apps/gr.brownbear.Zatrikion.svg \
            ~/.local/share/icons/hicolor/scalable/apps/
    EOS
  end

  test do
    assert_path_exists bin/"zatrikion"
    assert_path_exists prefix/"share/zatrikion/zatrikion/__init__.py"
    assert_path_exists prefix/"share/zatrikion/chess/__init__.py"
    assert_path_exists prefix/"share/applications/gr.brownbear.Zatrikion.desktop"
    # The wrapper must reference Homebrew's python, not a bare `python3`.
    assert_match formula_opt_bin("python@3.15").to_s, (bin/"zatrikion").read
  end
end
