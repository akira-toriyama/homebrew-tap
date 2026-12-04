class Facet < Formula
  desc "Workspace + window manager for macOS — tree sidebar & TS3-style grid"
  homepage "https://github.com/akira-toriyama/facet"
  # `url` / `sha256` are bumped automatically by the facet repo's
  # `.github/workflows/update-tap.yml` on every Published release.
  # Placeholder values here are good for the first run; the first
  # bump rewrites them to the real v1.x.y tag + tarball sha256.
  url "https://github.com/akira-toriyama/facet/archive/refs/tags/v7.0.2.tar.gz"
  sha256 "ec491e7d2d8e7b13709b92b8ad8931666a0df27248d8f2ba20385ec7469104d9"
  license "MIT"
  head "https://github.com/akira-toriyama/facet.git", branch: "main"

  # swift-tools-version 6.0 requires a Swift 6 toolchain. Builds with
  # the Xcode CLT swift just as well as a full Xcode.app — no full
  # IDE required at install time. macOS 26 (Tahoe) is the floor:
  # facet's Package.swift declares `platforms: [.macOS("26.0")]`.
  depends_on macos: :tahoe

  def install
    # SwiftPM resolves sill + swift-toml-edit (and their transitive
    # packages) from GitHub; --disable-sandbox lets swiftpm fetch and
    # write its cache under brew's restricted home.
    system "swift", "build", "--disable-sandbox", "-c", "release"

    app = prefix/"Facet.app"
    (app/"Contents/MacOS").mkpath
    (app/"Contents/Resources").mkpath
    cp "Info.plist", app/"Contents/Info.plist"
    cp ".build/release/facet", app/"Contents/MacOS/facet"

    # SwiftPM resource bundles (sill_ThemeKit.bundle: sill's vendored
    # SVG icons). Without it the first glyph lookup (e.g. a tree
    # badge) ends in the fatalError of SwiftPM's generated
    # Bundle.module accessor: no path the accessor tries holds the
    # bundle in an installed keg (the building machine's .build dir,
    # which some SwiftPM versions also try, is gone after install).
    # sill checks the sealed Contents/Resources first; the app root is
    # no option, codesign rejects unsealed contents there. Mirrors
    # facet's package.sh, and must precede codesign so the seal covers
    # it.
    Dir[".build/release/*.bundle"].each { |b| cp_r b, app/"Contents/Resources" }

    # Info.plist's CFBundleIconFile = AppIcon.
    cp "AppIcon.icns", app/"Contents/Resources/AppIcon.icns" if File.exist?("AppIcon.icns")

    # Stamp the release version, as package.sh does from the git tag: a
    # tarball has no tag, and the committed Info.plist value is only a
    # fallback.
    system "/usr/libexec/PlistBuddy", "-c",
           "Set :CFBundleShortVersionString #{version}", app/"Contents/Info.plist"

    # Ship the signing helper under share/ so users can recover the
    # persistent-TCC path later via `brew reinstall`, without needing
    # the source repo.
    pkgshare.install "setup-signing-cert.sh"
    chmod 0755, pkgshare/"setup-signing-cert.sh"

    # Ad-hoc sign the bundle. We intentionally don't try to set up
    # the persistent "facet Local Signing" identity here —
    # Homebrew's build sandbox blocks `security` from touching the
    # user's login keychain, so any attempt would fail silently and
    # fall back to ad-hoc anyway (verified during chord's 0.3.3
    # investigation). The user runs `facet --resign` once after
    # install / upgrade to swap in the stable identity — same
    # pattern as chord and stroke.
    system "codesign", "--force", "--sign", "-", app

    # Same binary doubles as the thin CLI client (--view=* /
    # --theme / --resign / etc).
    bin.install_symlink app/"Contents/MacOS/facet" => "facet"
  end

  def caveats
    <<~EOS
      facet is a GUI agent (LSUIElement) — workspace + window
      manager using only public macOS Accessibility APIs.

      ── One-time signing setup (preserves Accessibility + Screen
         Recording grants across upgrades) ──

      Homebrew's build sandbox can't touch your login keychain, so
      `brew install`/`brew upgrade facet` produces an ad-hoc-signed
      Facet.app — macOS would otherwise re-prompt for Accessibility
      + Screen Recording every upgrade. Run these ONCE on first
      install:

        #{opt_pkgshare}/setup-signing-cert.sh   # "facet Local Signing"
        facet --resign                           # re-signs + restart

      After every subsequent `brew upgrade facet`, just run:

        facet --resign

      Verify the persistent identity took:

        codesign -dvv #{opt_prefix}/Facet.app
        # expect: Authority="facet Local Signing"

      ── First-run setup ──

      Launch the panel:
        open #{opt_prefix}/Facet.app

      Grant Accessibility to "facet" on first launch (System Settings →
      Privacy & Security → Accessibility) or clicks/drags will not
      work. Grant Screen Recording too if you want grid-view
      thumbnails.

      Drop in a config:
        curl --create-dirs -o ~/.config/facet/config.toml \\
          https://raw.githubusercontent.com/akira-toriyama/facet/main/config.toml

      CLI (no GUI / Accessibility needed):
        facet --view=tree | --view=grid | --hide=NAME | --toggle=NAME
        facet --theme="terminal" | "cute" | "system"
        facet --help
    EOS
  end

  test do
    assert_path_exists prefix/"Facet.app/Contents/MacOS/facet"
    assert_path_exists prefix/"Facet.app/Contents/Resources/sill_ThemeKit.bundle"
  end
end
