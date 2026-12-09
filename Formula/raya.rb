# Raya, the programming language from Riptide: https://riptidecompute.com/raya
#   brew install riptide-compute/tap/raya
# Updated for each release from the SHA256SUMS next to the downloads.
class Raya < Formula
  desc "Programming language from Riptide: exact maths, SIMD and the CPU's matrix unit"
  homepage "https://riptidecompute.com/raya"
  version "0.4.4"
  license "BSD-3-Clause"

  deprecate! date: "2026-12-09", because: "is now available by licence or invitation: https://riptidecompute.com/access"

  on_macos do
    on_arm do
      url "https://riptidecompute.com/downloads/0.4.4/raya-0.4.4-macos-arm64.zip"
      sha256 "b1042e87d589959667ede08713fa7ebafd30014ea4f95f4cb93b731a90bd787d"
    end
    on_intel do
      url "https://riptidecompute.com/downloads/0.4.4/raya-0.4.4-macos-x64.zip"
      sha256 "f03d42a2f4717d1e0249eb9c843f2647b032c35c7f5fa76922ca8c7dfec147a9"
    end
  end

  on_linux do
    on_intel do
      url "https://riptidecompute.com/downloads/0.4.4/raya-0.4.4-linux-x64.zip"
      sha256 "28d0efadb66de54a2f098201df1dab3731185539a424ffece99a907ff18dbfa1"
    end
    on_arm do
      url "https://riptidecompute.com/downloads/0.4.4/raya-0.4.4-linux-arm64.zip"
      sha256 "d0e4a94a368eabfae1b676eac7c020f40ea32214d56e95187102aeb5adc610ee"
    end
  end

  # The zip has exactly one top folder (raya-sdk/ from 0.4.0; dart-sdk/ before) and Homebrew unpacks into it, so the
  # current directory is the SDK root whatever that folder is called. The whole tree goes to prefix/sdk (not libexec: Homebrew rewrites the
  # install name of libraya_runtime.dylib to its keg path, and that path has to be short enough for the dylib's header);
  # only `raya` is exposed (bin/raya is the one entry point; rayavm, rayaaotruntime, utils/ and snapshots/ stay private).
  def install
    odie "unexpected Raya zip layout: no bin/raya at the top folder" unless File.executable?("bin/raya")
    (prefix/"sdk").install Dir["*"]
    # a tiny exec wrapper, not a symlink: the pre-branding bin/raya shell launcher resolves its SDK from a relative
    # symlink wrongly (found 2026-11-30), and a wrapper works for the native launcher too
    bin.write_exec_script prefix/"sdk/bin/raya"
  end

  test do
    (testpath/"hello.ray").write("void main() => print('hello from raya');\n")
    assert_equal "hello from raya", shell_output("#{bin}/raya run #{testpath}/hello.ray").strip
  end
end
