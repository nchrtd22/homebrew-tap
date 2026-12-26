cask "zatrikion" do
  os linux: "linux"

  version "0.2.0"
  sha256 "9138994567ae93f75b2af0db6e801c904f0d270313a3fc40c2ab2950c3b73260"

  # Tracks the nchrtd22 fork (upstream: giannistolou/zatrikion).
  url "https://github.com/nchrtd22/zatrikion/releases/download/v#{version}/Zatrikion-#{version}-x86_64.AppImage"
  name "Zatrikion"
  desc "Play on Lichess and review your games with Stockfish"
  homepage "https://github.com/nchrtd22/zatrikion"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :x86_64
  depends_on formula: "librsvg" # rsvg-convert: SVG -> PNG icon
  depends_on formula: "squashfs"
  depends_on :linux

  binary "zatrikion-wrapper", target: "zatrikion"

  preflight_steps do
    # Avoid version splitting inside the serialised steps.
    move "Zatrikion-*.AppImage", "Zatrikion.AppImage", source_glob: true
    set_permissions "Zatrikion.AppImage", "+x"
    run "Zatrikion.AppImage", args: ["--appimage-extract"], base: :staged_path, chdir: "."
    remove "Zatrikion.AppImage"

    mkdir_p ".local/share/applications", base: :home
    mkdir_p ".local/share/icons/hicolor/512x512/apps", base: :home

    # AppRun self-locates its AppDir via readlink, so the extracted
    # squashfs-root tree is fully self-contained. Keep the wrapper.
    write_file "zatrikion-wrapper", <<~SH
      #!/bin/sh
      exec "{{staged_path}}/squashfs-root/AppRun" "$@"
    SH
    set_permissions "zatrikion-wrapper", "0755"
  end

  postflight_steps do
    # Point the desktop entry at the Homebrew binary instead of "AppRun".
    # Keeps upstream's Keywords, Categories and translations intact.
    run "/bin/sed", args:        ["-e", "s|^Exec=AppRun|Exec={{HOMEBREW_PREFIX}}/bin/zatrikion|",
                                  "{{staged_path}}/squashfs-root/gr.brownbear.Zatrikion.desktop"],
                    stdout_path: "gr.brownbear.Zatrikion.desktop"
    copy "gr.brownbear.Zatrikion.desktop",
         ".local/share/applications/gr.brownbear.Zatrikion.desktop", target_base: :home
    # Payload ships only an SVG; convert to a 512x512 PNG, the dir every
    # index.theme declares (strict lookup skips undeclared dirs).
    run "{{HOMEBREW_PREFIX}}/opt/librsvg/bin/rsvg-convert",
        args: ["-w", "512", "-h", "512",
               "{{staged_path}}/squashfs-root/gr.brownbear.Zatrikion.svg",
               "-o", "gr.brownbear.Zatrikion.png"],
        base: :staged_path, chdir: "."
    copy "gr.brownbear.Zatrikion.png",
         ".local/share/icons/hicolor/512x512/apps/gr.brownbear.Zatrikion.png", target_base: :home
  end

  uninstall_postflight_steps do
    remove ".local/share/applications/gr.brownbear.Zatrikion.desktop", base: :home
    remove ".local/share/icons/hicolor/512x512/apps/gr.brownbear.Zatrikion.png", base: :home
  end

  # GTK app: settings.json in ~/.config/zatrikion, games.db in
  # ~/.local/share/zatrikion (see ui/app.py in the payload). On first run
  # it renames the old "brownbear-chess" dirs into these, so zap only
  # needs the current names.
  zap trash: [
    "~/.config/zatrikion",
    "~/.local/share/zatrikion",
  ]
end
