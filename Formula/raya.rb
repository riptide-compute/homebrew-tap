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
      sha256 "ce1e548004977af13dda75524d8484f2fb13d7ef11fdc199cdd22f464c11bb56"
    end
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-macos-x64.zip"
      sha256 "859f3b101953c72b9651d3fdc35d21a8f7ca4c2d2e1cf7fbc2db2cb78fb1c428"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-x64.zip"
      sha256 "95c789bf15fddefb35f2ace0d8b17f90e50c75710bb3b3118d11cdc7a00b9af4"
    end
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.0/raya-0.4.0-linux-arm64.zip"
      sha256 "eddcb72f35a99ef0f8a1a2d24b3c3f07997e4e37680022a06bf04074ba86b42f"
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
