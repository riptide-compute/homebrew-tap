# Raya, the programming language from Riptide: https://riptidecompute.com/raya
#   brew install riptide-compute/tap/raya
# Updated for each release from the GitHub release's SHA256SUMS.
class Raya < Formula
  desc "Programming language from Riptide: exact maths, SIMD and the CPU's matrix unit"
  homepage "https://riptidecompute.com/raya"
  version "0.4.1"
  license "BSD-3-Clause"

  on_macos do
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.1/raya-0.4.1-macos-arm64.zip"
      sha256 "f948ee576ae5a36ce0ee7b6ec7a15898b32495de29ad141d2bdd8591efcf6adf"
    end
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.1/raya-0.4.1-macos-x64.zip"
      sha256 "19f2c5820458ea2f83bc77223d948f09933dd5c36a06f8633da4b26f1872a750"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.1/raya-0.4.1-linux-x64.zip"
      sha256 "c232037c5025bd85b5cf6e54bbca02d8a0ef545946f1a6af325748d5338e05f3"
    end
    on_arm do
      url "https://github.com/riptide-compute/raya/releases/download/v0.4.1/raya-0.4.1-linux-arm64.zip"
      sha256 "163cdae91940cb6d6fdaf99a19b5f9c7909274f954cc6f9883e13485797ea523"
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
