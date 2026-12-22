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
    # SwiftPM resolves glance's dependencies at build time;
    # --disable-sandbox lets swiftpm write its cache under brew's
    # restricted HOME.
    system "swift", "build", "--disable-sandbox", "-c", "release"
    bin.install ".build/release/glance"
  end

  test do
    # --version prints the embedded version (matches the formula `version`).
    assert_match version.to_s, shell_output("#{bin}/glance --version")
  end
end
