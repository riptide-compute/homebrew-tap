# Raya, the programming language from Riptide: https://riptidecompute.com/raya
#   brew install riptide-compute/tap/raya
# Updated for each release from the GitHub release's SHA256SUMS.
class Raya < Formula
  desc "Programming language from Riptide: exact maths, SIMD and the CPU's matrix unit"
  homepage "https://riptidecompute.com/raya"
  version "0.4.0"
  license "BSD-3-Clause"

  on_macos do
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-macos-arm64.zip"
      sha256 "375a074cea5f8eb919959d510015656072ab4cf7ab126f3d4e738e54953c8799"
    end
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-macos-x64.zip"
      sha256 "adc2aa0a67fc78a23c250fef11ffb1c7098c2450428f8a3ada58485d3c14cc48"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-x64.zip"
      sha256 "df5ed5067001e81718ac9005888cfe1697d13786339af2431379239d4b55ed83"
    end
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-arm64.zip"
      sha256 "9e6542bbc8a70ccfebf41a5bafd9ec1c3dcbffe0deb878cd4b94e6b4d6d029c8"
    end
  end

  # The zip has exactly one top folder (raya-sdk/ from 0.4.0; dart-sdk/ before) and Homebrew unpacks into it, so the
  # current directory is the SDK root whatever that folder is called. The whole tree goes to libexec; only `raya` is
  # exposed (bin/raya is the one entry point; rayavm, rayaaotruntime, utils/ and snapshots/ stay private in libexec).
  def install
    odie "unexpected Raya zip layout: no bin/raya at the top folder" unless File.executable?("bin/raya")
    libexec.install Dir["*"]
    # a tiny exec wrapper, not a symlink: the pre-branding bin/raya shell launcher resolves its SDK from a relative
    # symlink wrongly (found 2026-11-30), and a wrapper works for the native launcher too
    bin.write_exec_script libexec/"bin/raya"
  end

  test do
    (testpath/"hello.ray").write("void main() => print('hello from raya');\n")
    assert_equal "hello from raya", shell_output("#{bin}/raya run #{testpath}/hello.ray").strip
  end
end
