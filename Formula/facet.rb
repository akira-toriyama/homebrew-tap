class Facet < Formula
  desc "Workspace + window manager for macOS — tree sidebar & TS3-style grid"
  homepage "https://github.com/akira-toriyama/facet"
  # `url` / `sha256` are bumped automatically by the facet repo's
  # `.github/workflows/update-tap.yml` on every Published release.
  # Placeholder values here are good for the first run; the first
  # bump rewrites them to the real v1.x.y tag + tarball sha256.
  url "https://github.com/akira-toriyama/facet/archive/refs/tags/v8.0.0.tar.gz"
  sha256 "19f4804cab9dc1a54db05cc38d761a8d12ae73d5ec86370c96bcffa6f924f648"
  license "MIT"
  head "https://github.com/akira-toriyama/facet.git", branch: "main"

  # swift-tools-version 6.0 requires a Swift 6 toolchain. Builds with
  # the Xcode CLT swift just as well as a full Xcode.app — no full
  # IDE required at install time. macOS 26 (Tahoe) is the floor:
  # facet's Package.swift declares `platforms: [.macOS("26.0")]`.
  depends_on macos: :tahoe

  def install
    # A plist that holds only the version, for the linker to put into the
    # binary. Started through the bin/facet symlink, facet does not find
    # Facet.app, and Bundle.main reads this plist.
    system "/usr/libexec/PlistBuddy", "-c",
           "Add :CFBundleShortVersionString string #{version}", buildpath/"version.plist"

    # SwiftPM resolves sill + swift-toml-edit (and their transitive
    # packages) from GitHub; --disable-sandbox lets swiftpm fetch and
    # write its cache under brew's restricted home.
    system "swift", "build", "--disable-sandbox", "-c", "release",
           "-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
           "-Xlinker", "__info_plist", "-Xlinker", buildpath/"version.plist"

    app = prefix/"Facet.app"
    (app/"Contents/MacOS").mkpath
    (app/"Contents/Resources").mkpath
    cp "Info.plist", app/"Contents/Info.plist"
    cp ".build/release/facet", app/"Contents/MacOS/facet"

    # Info.plist's CFBundleIconFile = AppIcon.
    cp "AppIcon.icns", app/"Contents/Resources/AppIcon.icns" if File.exist?("AppIcon.icns")

    # Stamp the release version, as package.sh does from the git tag: a
    # tarball has no tag, and the committed Info.plist value is only a
    # fallback.
    system "/usr/libexec/PlistBuddy", "-c",
           "Set :CFBundleShortVersionString #{version}", app/"Contents/Info.plist"

    # Ship the signing script under share/: the user runs it once in a
    # terminal to create the persistent identity (the caveats).
    pkgshare.install "setup-signing-cert.sh"
    chmod 0755, pkgshare/"setup-signing-cert.sh"

    # Ad-hoc sign the bundle. The persistent "facet Local Signing"
    # identity is not used here: an install cannot reach the user's login
    # keychain (measured on perch, see Formula/perch.rb). The user runs
    # `facet --resign` once after install / upgrade to swap in the stable
    # identity — same pattern as chord and wand.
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
    # Started through the bin/facet symlink, facet prints the version in the
    # binary's own plist. Started inside Facet.app, it prints the version in
    # the bundle's Info.plist.
    assert_match version.to_s, shell_output("#{bin}/facet --version")
    assert_match version.to_s, shell_output("#{prefix}/Facet.app/Contents/MacOS/facet --version")
    assert_match "USAGE", shell_output("#{bin}/facet --help")
  end
end
