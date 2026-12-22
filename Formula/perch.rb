class Perch < Formula
  desc "Keyboard-driven UI navigator for macOS — label everything, type to click"
  homepage "https://github.com/akira-toriyama/perch"
  # `url` / `sha256` are bumped by the perch repo's
  # `.github/workflows/update-tap.yml` on every Published release.
  url "https://github.com/akira-toriyama/perch/archive/refs/tags/v5.1.0.tar.gz"
  sha256 "47fa65b1e7f9d95074f8794e2755af6416e3cfb07a1b546c67c1fe62a63f9913"
  license "MIT"
  head "https://github.com/akira-toriyama/perch.git", branch: "main"

  # swift-tools-version 6.0 requires a Swift 6 toolchain. Builds with
  # the Xcode CLT swift just as well as a full Xcode.app — no full
  # IDE required at install time. macOS 26 (Tahoe) is the floor:
  # perch's Package.swift declares `platforms: [.macOS("26.0")]`.
  depends_on macos: :tahoe

  def install
    # SwiftPM resolves sill + swift-toml-edit (and their transitive
    # packages) from GitHub; --disable-sandbox lets swiftpm fetch and
    # write its cache under brew's restricted home.
    system "swift", "build", "--disable-sandbox", "-c", "release"

    app = prefix/"Perch.app"
    (app/"Contents/MacOS").mkpath
    (app/"Contents/Resources").mkpath
    cp "Info.plist", app/"Contents/Info.plist"
    cp ".build/release/perch", app/"Contents/MacOS/perch"

    # Info.plist's CFBundleIconFile = Perch.
    cp "assets/Perch.icns", app/"Contents/Resources/Perch.icns" if File.exist?("assets/Perch.icns")

    # Stamp the release version, as package.sh does from the git tag: a
    # tarball has no tag, and the committed Info.plist value is only a
    # fallback.
    system "/usr/libexec/PlistBuddy", "-c",
           "Set :CFBundleShortVersionString #{version}", app/"Contents/Info.plist"

    # Ship the signing helper under share/ so users can recover the
    # persistent-TCC path later via `brew reinstall`, without needing
    # to clone the source repo.
    pkgshare.install "setup-signing-cert.sh"
    chmod 0755, pkgshare/"setup-signing-cert.sh"

    # Hybrid signing (best-effort cert, loud fallback):
    # 1. Try to set up / reuse a stable per-user self-signed identity in
    #    the login keychain. When this works, the code-signing leaf hash
    #    stays constant across reinstalls, so TCC grants (Accessibility)
    #    persist across `brew upgrade`.
    # 2. If the script fails — locked login keychain, brew sandbox
    #    quirks, missing openssl, etc. — fall back to ad-hoc signing
    #    (always works) and emit a LOUD warning with a copy-pasteable
    #    recovery path. Without the warning the fallback is silent and
    #    users only notice when macOS re-prompts on every upgrade.
    sign_id = "-"
    if quiet_system "./setup-signing-cert.sh"
      id_file = ".signing-id"
      sign_id = File.read(id_file).strip if File.exist?(id_file)
    end
    system "codesign", "--force", "--sign", sign_id, app

    if sign_id == "-"
      opoo <<~EOS
        Could not set up a stable self-signed identity in the login keychain —
        signed Perch.app ad-hoc. The app works fine, but every
        `brew upgrade perch` produces a new code hash, so macOS will
        re-prompt for Accessibility on every upgrade.

        To make grants persist across upgrades, run once after install:
          #{opt_pkgshare}/setup-signing-cert.sh
          brew reinstall perch

        Verify:
          codesign -dvv #{opt_prefix}/Perch.app
          # expect: Authority="perch Local Signing"
      EOS
    else
      ohai "Signed Perch.app with stable self-signed identity " \
           "(\"#{sign_id}\") — TCC grants persist across upgrades."
    end

    # Same binary doubles as the thin CLI client (`perch daemon
    # --reload`, `perch config --validate`, …).
    bin.install_symlink app/"Contents/MacOS/perch" => "perch"
  end

  def caveats
    <<~EOS
      perch is a keyboard-driven UI navigator (LSUIElement, no Dock icon).
      Press the global hotkey (default shift+space), every clickable
      element in the frontmost native app gets a short letter label —
      type the label to click. Native macOS apps only; Chrome / Electron
      are out of scope for the MVP.

      First-run setup:
        1) Drop the config template:
             curl --create-dirs -o ~/.config/perch/config.toml \\
               https://raw.githubusercontent.com/akira-toriyama/perch/main/config.toml
        2) Launch the daemon once so macOS shows the AX prompt:
             open #{opt_prefix}/Perch.app
        3) Grant Accessibility to "perch" (System Settings → Privacy &
           Security → Accessibility), then relaunch with `perch`.

      CLI (no daemon needed for these):
        perch config --validate   check config.toml against the schema
        perch config --doctor     health check (AX / config / daemon / hotkey)
        perch --help              all domains and verbs

      Client commands (talk to the running daemon over DNC):
        perch daemon --reload     re-read config.toml live
        perch daemon --show       active hotkey + last activation
        perch daemon --quit       terminate the running daemon

      Auto-start on login (optional):
        Add #{opt_prefix}/Perch.app to System Settings → General → Login Items.

      Persistent Accessibility grants across `brew upgrade` need a stable
      code-signing identity. The install creates one automatically when it
      can; if the install warned that it signed Perch.app ad-hoc (or
      `codesign -dvv #{opt_prefix}/Perch.app` shows no Authority line),
      run once:
        #{opt_pkgshare}/setup-signing-cert.sh
        brew reinstall perch
    EOS
  end

  test do
    # --version prints the CFBundleShortVersionString that install stamps
    # into Perch.app. It reads Bundle.main, which does not find the bundle
    # when perch starts through the bin/perch symlink (measured on facet,
    # whose --version reads it the same way), so this check starts the
    # binary inside Perch.app. Each command in this test exits before perch
    # starts the agent: no AX, no hotkey.
    perch = prefix/"Perch.app/Contents/MacOS/perch"
    assert_equal "perch #{version}\n", shell_output("#{perch} --version")
    # `config --emit-schema` prints config.toml's JSON Schema.
    schema = shell_output("#{perch} config --emit-schema")
    assert_match "http://json-schema.org/draft-07/schema#", schema
    assert_match "\"title\" : \"perch config.toml\"", schema
    # perch finds ~ through CoreFoundation, which reads CFFIXED_USER_HOME
    # and ignores the HOME that brew sets to testpath: without the
    # override, perch validates the user's own ~/.config/perch/config.toml.
    # testpath holds no config file, so perch validates its defaults and
    # prints the summary on stdout.
    ENV["CFFIXED_USER_HOME"] = testpath.to_s
    assert_match "perch: loaded hotkey=shift+space",
                 shell_output("#{bin}/perch config --validate")
  end
end
