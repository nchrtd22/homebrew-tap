cask "vibe-desktop" do
  version "1.14.0"
  sha256 "d05110e8c23bebdda05a94f5ffe6a310d9dc9581f3c46bc8df5155e9302f2ab5"

  url "https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-#{version}-x86_64-linux.AppImage"
  name "Mistral Vibe"
  desc "Desktop client for Mistral AI Vibe"
  homepage "https://mistral.ai/products/vibe/"

  livecheck do
    url "https://storage.googleapis.com/mistralai-ci-desktop-app/latest-linux.yml"
    strategy :electron_builder
  end

  depends_on arch: :x86_64
  depends_on formula: "squashfs"
  depends_on :linux

  binary "vibe-desktop-wrapper", target: "vibe-desktop"

  preflight_steps do
    # Avoid version splitting inside the serialised steps.
    move "vibe-*.AppImage", "vibe-desktop.AppImage", source_glob: true
    set_permissions "vibe-desktop.AppImage", "+x"
    run "vibe-desktop.AppImage", args: ["--appimage-extract"], base: :staged_path, chdir: "."
    remove "vibe-desktop.AppImage"

    # AppRun (electron-builder) self-locates its AppDir via readlink, so the
    # extracted squashfs-root tree is fully self-contained. Keep the wrapper.
    write_file "vibe-desktop-wrapper", <<~SH
      #!/bin/sh
      exec "{{staged_path}}/squashfs-root/AppRun" "$@"
    SH
    set_permissions "vibe-desktop-wrapper", "0755"
  end

  postflight_steps do
    # Point the desktop entry at the Homebrew binary instead of "AppRun".
    # Keeps upstream's %U args, lechat:// URL handler (MimeType) and
    # StartupWMClass intact.
    run "/bin/sed", args:        ["-e", "s|^Exec=AppRun|Exec={{HOMEBREW_PREFIX}}/bin/vibe-desktop|",
                                  "{{staged_path}}/squashfs-root/ai.mistral.lechat.desktop.desktop"],
                    stdout_path: "ai.mistral.lechat.desktop.desktop"
    copy "ai.mistral.lechat.desktop.desktop",
         ".local/share/applications/ai.mistral.lechat.desktop.desktop", target_base: :home
    # Icon goes into the hicolor theme dir: spec-compliant launchers only
    # look in theme subdirs, not at bare files in the icons root.
    copy "squashfs-root/usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png",
         ".local/share/icons/hicolor/512x512/apps/le-chat-desktop.png", target_base: :home
  end

  uninstall_postflight_steps do
    remove ".local/share/applications/ai.mistral.lechat.desktop.desktop", base: :home
    remove ".local/share/icons/hicolor/512x512/apps/le-chat-desktop.png", base: :home
  end

  # Verified on a real first run: Electron userData and the updater cache.
  zap trash: [
    "~/.cache/le-chat-desktop-updater",
    "~/.config/le-chat-desktop",
  ]
end
