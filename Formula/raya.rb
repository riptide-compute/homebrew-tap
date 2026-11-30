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
      sha256 "022aa993711e99ccd89fae5b9a99d34db4fc79e122b8877bd30dc66c1cecb92c"
    end
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-macos-x64.zip"
      sha256 "7baa3f144077c93ec71fc0ff7cabccea5b77cdd02608319085d3151bdc768469"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-x64.zip"
      sha256 "57f8e6729b92be2d6bde5007a93334e02222fccee9b4dfc875019fe0d47c299e"
    end
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-arm64.zip"
      sha256 "7004756fc9b621114fa763cad89f960220cb1864720690240b64ef7144f28807"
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
