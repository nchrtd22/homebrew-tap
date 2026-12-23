cask "neo" do
  os linux: "linux"

  version "2.0.3"
  sha256 "cc8ca0714d158a8142fb6f68a91a1e7013a8722008f7d15bf585dc9ec09a73ab"

  url "https://github.com/hughhowey/neo/releases/download/v#{version}/NEO-x86_64.AppImage"
  name "NEO"
  desc "Distraction-free word processor for authors"
  homepage "https://github.com/hughhowey/neo"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :x86_64
  depends_on formula: "squashfs"
  depends_on :linux

  binary "neo-wrapper", target: "neo"

  preflight_steps do
    # Upstream's Linux filename is versionless; normalize it for the steps below.
    move "NEO-x86_64.AppImage", "NEO.AppImage"
    set_permissions "NEO.AppImage", "+x"
    run "NEO.AppImage", args: ["--appimage-extract"], base: :staged_path, chdir: "."
    remove "NEO.AppImage"

    mkdir_p ".local/share/applications", base: :home
    mkdir_p ".local/share/icons/hicolor/512x512/apps", base: :home

    # AppRun (electron-builder) self-locates its AppDir via readlink, so the
    # extracted squashfs-root tree is fully self-contained. Keep the wrapper.
    write_file "neo-wrapper", <<~SH
      #!/bin/sh
      exec "{{staged_path}}/squashfs-root/AppRun" "$@"
    SH
    set_permissions "neo-wrapper", "0755"
  end

  postflight_steps do
    # Point the desktop entry at the Homebrew binary instead of "AppRun".
    # Keeps upstream's %U args, Keywords and StartupWMClass intact.
    run "/bin/sed", args:        ["-e", "s|^Exec=AppRun|Exec={{HOMEBREW_PREFIX}}/bin/neo|",
                                  "{{staged_path}}/squashfs-root/neo.desktop"],
                    stdout_path: "neo.desktop"
    copy "neo.desktop", ".local/share/applications/neo.desktop", target_base: :home
    # Payload ships only 1024x1024; stock hicolor index.theme does not
    # declare that dir, so strict lookup (Compass) never scans it. Place
    # the image in 512x512/apps, which every index.theme declares.
    copy "squashfs-root/usr/share/icons/hicolor/1024x1024/apps/neo.png",
         ".local/share/icons/hicolor/512x512/apps/neo.png", target_base: :home
  end

  uninstall_postflight_steps do
    remove ".local/share/applications/neo.desktop", base: :home
    remove ".local/share/icons/hicolor/512x512/apps/neo.png", base: :home
  end

  # Electron userData. The app sets its name at runtime; both plausible
  # names are listed — adjust after your first run if only one is created.
  zap trash: [
    "~/.config/neo",
    "~/.config/NEO",
  ]
end
