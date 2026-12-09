# Raya, the programming language from Riptide: https://riptidecompute.com/raya
#   brew install riptide-compute/tap/raya
# Updated for each release from the SHA256SUMS next to the downloads.
class Raya < Formula
  desc "Programming language from Riptide: exact maths, SIMD and the CPU's matrix unit"
  homepage "https://riptidecompute.com/raya"
  version "0.4.3"
  license "BSD-3-Clause"

  on_macos do
    on_arm do
      url "https://riptidecompute.com/downloads/0.4.3/raya-0.4.3-macos-arm64.zip"
      sha256 "890e511a603bc8c9350c0fe0910f9c2ffc76938d233aba4171a00ded025bf146"
    end
    on_intel do
      url "https://riptidecompute.com/downloads/0.4.3/raya-0.4.3-macos-x64.zip"
      sha256 "8404afe6d78701f388760f36a5484022a9eef3adfaaf80a545e71eb8dd1e5040"
    end
  end

  on_linux do
    on_intel do
      url "https://riptidecompute.com/downloads/0.4.3/raya-0.4.3-linux-x64.zip"
      sha256 "1ff1e512ba7ebb4d021c3bad245bf19bb863d4888cab299be95dbadbfd0d41f4"
    end
    on_arm do
      url "https://riptidecompute.com/downloads/0.4.3/raya-0.4.3-linux-arm64.zip"
      sha256 "1b54c909ccc0ab19c4c35bb3bec8b429284e97f590ba321d4de2e209153d3b3a"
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
