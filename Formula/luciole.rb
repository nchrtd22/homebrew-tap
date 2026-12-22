# frozen_string_literal: true

# Luciole — native Wayland file manager (https://github.com/noctalia-dev/luciole)
#
# Why a formula and not a cask: upstream ships ONLY source tarballs — no
# AppImage, Flatpak or binary releases — so there is no prebuilt artifact to
# wrap. This formula builds from the release tarball.
#
# Verified 2026-12 against Bluefin Dakota (GNOME OS base, multiarch layout
# /usr/lib/x86_64-linux-gnu): every pkg-config dependency exists in
# homebrew-core, and homebrew-core's gcc (16.2.0) matches the version
# upstream verifies against (GCC/libstdc++ 16.2, glibc).
#
# Three host-specific workarounds, each earned by a failed build attempt
# on 2026-12-21, plus two fixes earned by the CI smoke-test on 2026-12-22
# (fails_with gcc<=13 below, and brewed-first -rpath-link order in install):
#  1. stb/stb_image_resize2.h — no homebrew-core formula ships it (the header
#     moved out of nothings/stb into its own repo in Oct 2026). Vendored below
#     as a pinned resource; upstream's own Alpine CI uses the same
#     include-directory trick. Both the C and the C++ compiler check for the
#     header (main meson.build uses cpp.has_header, lib/meson.build uses the
#     C compiler), so both C_INCLUDE_PATH and CPLUS_INCLUDE_PATH are set.
#     (Attempt 1 failed on the C check before C_INCLUDE_PATH was added.)
#  2. egl/glesv2 — there is no libglvnd formula; lib/meson.build explicitly
#     falls back to wayland-egl (shipped by the wayland formula) and libepoxy.
#     In practice brew's mesa (pulled in via libepoxy's dep tree) provides
#     egl.pc/glesv2.pc, so those resolve directly.
#  3. System lib dir at link time — Homebrew's binutils ld does not search
#     this host's multiarch dir, so indirect deps of brewed libs fail to link
#     (attempt 2: libkrb5, pulled in via curl, needs libresolv.so.2 and
#     libpthread.so.0 from /usr/lib/x86_64-linux-gnu — "not found"). Fixed
#     with -Wl,-rpath-link passed as meson link args (link-time only; does
#     not change the runtime RPATH superenv bakes).
#
# Runtime design:
#  - Homebrew's Linux superenv bakes RPATHs for all run-time deps AND for
#    opt/gcc/lib/gcc/current (libstdc++) into the binary at build time — which
#    is why gcc is a full dependency here, not build-only: it must never be
#    autoremoved while luciole is installed.
#  - The brewed glib does not search the host's GIO module directory, so the
#    bin/luciole wrapper exports GIO_EXTRA_MODULES pointing at the system
#    GVfs/dconf modules (Trash, network folders, settings). The wrapper probes
#    the common layouts instead of hardcoding one.
class Luciole < Formula
  desc "Native Wayland file manager with tabs, split view and Miller columns"
  homepage "https://github.com/noctalia-dev/luciole"
  url "https://github.com/noctalia-dev/luciole/releases/download/v1.3.0/luciole-v1.3.0.tar.gz"
  sha256 "3181301b47363956c52930f4c27c0332c9ce73975c3cd67d47d02e52221fca10"
  license "MIT"

  livecheck do
    url "https://github.com/noctalia-dev/luciole/releases/latest"
    strategy :github_latest
  end

  depends_on "meson" => :build
  depends_on "ninja" => :build
  depends_on "pkgconf" => :build

  depends_on "acl" # libacl
  depends_on "cairo" # cairo, cairo-ft
  depends_on "curl" # libcurl
  depends_on "fontconfig"
  depends_on "freetype" # freetype2
  depends_on "gcc" # C++23 toolchain; also provides the libstdc++ runtime in the baked RPATH
  depends_on "gdk-pixbuf"
  depends_on "glib" # glib-2.0, gio-2.0, gio-unix-2.0
  depends_on "harfbuzz"
  depends_on "libarchive"
  depends_on "libepoxy" # epoxy: upstream's fallback for egl/glesv2 (no libglvnd formula)
  depends_on "libpng"
  depends_on "librsvg" # librsvg-2.0
  depends_on "libxkbcommon" # xkbcommon
  depends_on "libxml2" # libxml-2.0
  depends_on :linux
  depends_on "nlohmann-json"
  depends_on "pango" # pango, pangocairo, pangoft2
  depends_on "tomlplusplus"
  depends_on "wayland" # wayland-client, wayland-egl, wayland-cursor, wayland-scanner
  depends_on "wayland-protocols"
  depends_on "xz" # liblzma

  # Luciole needs C++23 <print> (libstdc++ headers from GCC 14+). Homebrew on
  # Linux tries the system gcc-13 first (its Linux CI baseline is Ubuntu 24.04,
  # whose default gcc is 13); machines that ship /usr/bin/gcc-13 (e.g. GitHub
  # runner images) would select it and fail to build. Mark GCC 13 and older as
  # failing so the selection falls through to the brewed gcc (16), which is a
  # full dependency of this formula anyway.
  fails_with :gcc do
    version "13"
    cause "requires C++23 <print>, which needs libstdc++ from GCC 14 or newer"
  end

  # stb_image_resize2 v2.51 (2026-11-17), public domain / MIT, single header.
  # Pinned to the commit whose content hash is declared here.
  resource "stb_image_resize2" do
    url "https://raw.githubusercontent.com/nothings/stb_image_resize/a4f303e34a92d1410d510cbe85a1781ce4b8c9fd/stb_image_resize2.h"
    sha256 "9a653683b5fafba0f5c7911d163ede7d92c64dcd1e482407bd8b44aa155925ce"
  end

  def install
    # Place the vendored header where the build looks for it:
    # <dir>/stb/stb_image_resize2.h. GCC honours C_INCLUDE_PATH for C and
    # CPLUS_INCLUDE_PATH for C++ — meson checks the header with BOTH compilers
    # (cpp.has_header in meson.build, cc.has_header in lib/meson.build), and the
    # actual TU that includes it (stb_image_resize_impl.cpp) is C++.
    resource("stb_image_resize2").stage do
      (buildpath/"stb-include/stb").mkpath
      cp "stb_image_resize2.h", buildpath/"stb-include/stb/stb_image_resize2.h"
    end
    ENV.prepend_path "C_INCLUDE_PATH", buildpath/"stb-include"
    ENV.prepend_path "CPLUS_INCLUDE_PATH", buildpath/"stb-include"

    # Packager-recommended options (upstream PACKAGING.md): no tests, no
    # CPU-local optimisations, explicit revision for archive builds (the
    # release tarball has no .git for `git describe`).
    args = %W[
      -Dtests=disabled
      -Dbenchmarks=false
      -Dnative_optimizations=false
      -Dbuild_revision=v#{version}
    ]

    # Link-time library search path (-rpath-link affects linking only; it does
    # not change the runtime RPATH superenv bakes). ORDER MATTERS: ld searches
    # -rpath-link dirs before -rpath dirs, so the brewed dirs must come first.
    # Otherwise an older system lib shadows the brewed one and the link fails
    # (CI smoke-test 2026-12-22: Ubuntu runner images ship a system libpcre2
    # older than 10.47, which lacks the @PCRE2_10.47 symbols the brewed glib
    # was built against — "undefined reference to pcre2_...@PCRE2_10.47").
    # The system multiarch dirs stay last: brewed curl/libkrb5 need glibc libs
    # (libresolv, libpthread) that are not in ld's default search path on
    # GNOME OS (workaround 3 above). All probed, nothing hardcoded.
    brew_link_dirs = recursive_dependencies.map { |d| d.opt_lib.to_s }.select { |d| Dir.exist?(d) }.uniq
    system_link_dirs = %w[/usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu /usr/lib64 /usr/lib]
                       .select { |d| Dir.exist?(d) }
    link_dirs = brew_link_dirs + system_link_dirs
    unless link_dirs.empty?
      link_args = link_dirs.map { |d| "-Wl,-rpath-link,#{d}" }.join(" ")
      args << "-Dc_link_args=#{link_args}" << "-Dcpp_link_args=#{link_args}"
    end

    system "meson", "setup", "build", *args, *std_meson_args
    system "meson", "compile", "-C", "build", "--verbose"
    system "meson", "install", "-C", "build"

    # Keep the real binary in libexec; bin/luciole becomes a small wrapper
    # that exports GIO_EXTRA_MODULES so the brewed glib loads the host's
    # GVfs/dconf GIO modules. All brewed library paths (and the gcc runtime)
    # are already baked into the binary as RPATH by Homebrew's superenv.
    libexec.mkpath
    mv bin/"luciole", libexec/"luciole-real"
    (bin/"luciole").write <<~SH
      #!/bin/sh
      # Homebrew wrapper for Luciole — generated by Formula/luciole.rb.
      # Probe the common GIO module dirs (GNOME OS multiarch, Fedora lib64,
      # plain lib) so the brewed glib can load the host's GVfs/dconf modules.
      for d in /usr/lib/x86_64-linux-gnu/gio/modules /usr/lib64/gio/modules /usr/lib/gio/modules; do
        [ -d "$d" ] && export GIO_EXTRA_MODULES="$d${GIO_EXTRA_MODULES:+:${GIO_EXTRA_MODULES}}"
      done
      exec "#{libexec}/luciole-real" "$@"
    SH
    chmod 0755, bin/"luciole"
  end

  def caveats
    <<~EOS
      Run Luciole with: luciole

      The bin/luciole wrapper points the brewed glib at the system GVfs
      modules, so Trash and network folders work. All other library paths
      are baked into the binary by Homebrew at build time.

      Optional: an application-launcher entry and D-Bus activation additionally
      require adding Homebrew's share directory to XDG_DATA_DIRS (e.g. via
      ~/.config/environment.d/) and logging out and back in. Not needed for
      running Luciole from the terminal.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/luciole --version")
  end
end
