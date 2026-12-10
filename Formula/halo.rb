class Halo < Formula
  desc "Neon ring around the active window on macOS — drag-follow + focus flash"
  homepage "https://github.com/akira-toriyama/halo"
  # `url` / `sha256` are bumped by the halo repo's
  # `.github/workflows/update-tap.yml` on every Published release.
  url "https://github.com/akira-toriyama/halo/archive/refs/tags/v4.1.1.tar.gz"
  sha256 "9c5d942ab7b032f04d9167982b100b3a5de19c83ef03bb67ebdf0c7033b6c6d7"
  license "MIT"
  head "https://github.com/akira-toriyama/halo.git", branch: "main"

  # swift-tools-version 6.0 requires a Swift 6 toolchain. Builds with
  # the Xcode CLT swift just as well as a full Xcode.app — no full
  # IDE required at install time. macOS 26 (Tahoe) is the floor —
  # halo's Package.swift declares `platforms: [.macOS("26.0")]` (the
  # floor sill raised for its SwiftUI migration), so an older host
  # would only fail later inside `swift build`.
  depends_on macos: :tahoe

  def install
    # SwiftPM resolves sill + swift-toml-edit (and their transitive
    # packages) from GitHub; --disable-sandbox lets swiftpm fetch and
    # write its cache under brew's restricted home.
    system "swift", "build", "--disable-sandbox", "-c", "release"

    app = prefix/"Halo.app"
    (app/"Contents/MacOS").mkpath
    (app/"Contents/Resources").mkpath
    cp "Info.plist", app/"Contents/Info.plist"
    cp ".build/release/halo", app/"Contents/MacOS/halo"

    # SwiftPM resource bundles. The build produces one for each linked
    # module that carries resources (sill's ThemeKit does) and none
    # while halo links no such module. A lookup without the bundle
    # ends in the fatalError of SwiftPM's generated Bundle.module
    # accessor: no path the accessor tries holds the bundle in an
    # installed keg. sill checks the sealed Contents/Resources first;
    # at the app root, codesign rejects the bundle as unsealed
    # contents. Must precede codesign so the seal covers it.
    Dir[".build/release/*.bundle"].each { |b| cp_r b, app/"Contents/Resources" }

    # Info.plist's CFBundleIconFile = AppIcon.
    cp "AppIcon.icns", app/"Contents/Resources/AppIcon.icns" if File.exist?("AppIcon.icns")

    # Stamp the release version, as package.sh does from the git tag: a
    # tarball has no tag, and the committed Info.plist value is only a
    # fallback.
    system "/usr/libexec/PlistBuddy", "-c",
           "Set :CFBundleShortVersionString #{version}", app/"Contents/Info.plist"

    # Ad-hoc signing. The ring is read-only (private SkyLight + a
    # click-through overlay), but focus-shake moves the focused window
    # via Accessibility, and TCC keys that grant to the signing identity
    # — so an ad-hoc-signed upgrade drops it (the caveats say so). The
    # self-signed-cert step halo's package.sh offers is a dev-loop
    # convenience, not something a formula can do.
    system "codesign", "--force", "--sign", "-", app
  end

  def caveats
    <<~EOS
      halo draws a neon ring around your active window. It's a GUI agent
      (LSUIElement, no Dock icon, never steals focus). The ring needs no
      permissions; the optional focus-shake (on by default) moves the
      focused window via Accessibility.

      Grant halo Accessibility for focus-shake (System Settings → Privacy
      & Security → Accessibility), or set `shake = false` in config.toml
      to keep halo permission-free. Homebrew installs are ad-hoc signed,
      so re-grant after each `brew upgrade halo`.

      Launch:
        open #{opt_prefix}/Halo.app

      Drop in a config (optional — sensible defaults otherwise):
        curl --create-dirs -o ~/.config/halo/config.toml \\
          https://raw.githubusercontent.com/akira-toriyama/halo/main/config.toml

      Auto-start on login (optional):
        Add #{opt_prefix}/Halo.app to System Settings → General → Login Items.
    EOS
  end

  test do
    assert_path_exists prefix/"Halo.app/Contents/MacOS/halo"
  end
end
