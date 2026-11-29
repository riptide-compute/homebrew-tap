# Raya, the programming language from Riptide: https://riptidecompute.com/raya
#   brew install riptide-compute/tap/raya
# Updated for each release from the GitHub release's SHA256SUMS.
class Raya < Formula
  desc "Programming language from Riptide: exact maths, SIMD and the CPU's matrix unit"
  homepage "https://riptidecompute.com/raya"
  version "0.3.5"
  license "BSD-3-Clause"

  on_macos do
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/raya-0.3.5/raya-0.3.5-macos-arm64.zip"
      sha256 "MACOS_ARM64_SHA256"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/raya-0.3.5/raya-0.3.5-linux-x64.zip"
      sha256 "LINUX_X64_SHA256"
    end
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/raya-0.3.5/raya-0.3.5-linux-arm64.zip"
      sha256 "LINUX_ARM64_SHA256"
    end
  end

  def install
    libexec.install Dir["*"]
    bin.install_symlink libexec/"bin/raya"
  end

  test do
    (testpath/"hello.ray").write("void main() => print('hello from raya');\n")
    assert_equal "hello from raya", shell_output("#{bin}/raya run #{testpath}/hello.ray").strip
  end
end
