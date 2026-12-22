class Glance < Formula
  desc "One-shot CLI that shows stdin in a non-activating macOS popover"
  homepage "https://github.com/akira-toriyama/glance"
  # `url` / `sha256` are bumped by the glance repo's
  # `.github/workflows/update-tap.yml` on every published release that
  # is not a prerelease.
  url "https://github.com/akira-toriyama/glance/archive/refs/tags/v2.0.1.tar.gz"
  sha256 "b24d52fd62fc0ee28cbc211af68c1066442e3695e1823e92f77c0693c8291179"
  license "MIT"
  head "https://github.com/akira-toriyama/glance.git", branch: "main"

  # Builds with the Swift toolchain from Xcode *or* the Command Line Tools
  # (full Xcode.app not required). macOS 26 (Tahoe) is the floor: glance's
  # Package.swift declares `platforms: [.macOS("26.0")]`.
  depends_on macos: :tahoe

  def install
    # A plist that holds only the version, for the linker to put into the
    # binary. glance has no .app, so this is the plist that Bundle.main reads.
    system "/usr/libexec/PlistBuddy", "-c",
           "Add :CFBundleShortVersionString string #{version}", buildpath/"version.plist"

    # Homebrew sets CC to its compiler shim, which exits 1 when the HOMEBREW_*
    # variables are missing. SwiftPM 6.4.4 (Xcode 27.3) hands CC to Swift Build,
    # which runs it without them, so a C source such as swift-cmark's fails to
    # compile (homebrew-tap#44). With CC unset, SwiftPM uses the clang of the
    # toolchain that swift comes from.
    ENV.delete "CC"

    # SwiftPM resolves glance's dependencies at build time;
    # --disable-sandbox lets swiftpm write its cache under brew's
    # restricted HOME.
    system "swift", "build", "--disable-sandbox", "-c", "release",
           "-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
           "-Xlinker", "__info_plist", "-Xlinker", buildpath/"version.plist"
    bin.install ".build/release/glance"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/glance --version")
    # glance --version prints a constant from glance's source, so the plist
    # that install puts into the binary has a check of its own.
    assert_match "\"CFBundleShortVersionString\" = \"#{version}\";",
                 shell_output("launchctl plist __TEXT,__info_plist #{bin}/glance")
  end
end
