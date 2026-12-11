class Glance < Formula
  desc "One-shot CLI that shows stdin in a non-activating macOS popover"
  homepage "https://github.com/akira-toriyama/glance"
  # `url` / `sha256` are bumped by the glance repo's
  # `.github/workflows/update-tap.yml` on every published release that
  # is not a prerelease.
  url "https://github.com/akira-toriyama/glance/archive/refs/tags/v2.0.0.tar.gz"
  sha256 "8b7570c80b400517bf1ab346e14ae7c0b9af0de0731cae2d82301dedb04d746d"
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
    assert_match "red-probe-string-that-glance-never-prints", shell_output("#{bin}/glance --version")
  end
end
