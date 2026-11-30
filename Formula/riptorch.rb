# Riptorch, the PyTorch-compatible library from Riptide: https://riptidecompute.com
#   brew install riptide-compute/tap/riptorch
#
# Riptorch is a Python library, not a command: this formula pip-installs the PyPI wheel (the real, unmodified
# file; sha256 pinned per arch) for Homebrew's Python 3.15, so `python3.15 -c "import riptorch"` works. For any
# other Python, a virtualenv, uv or conda, use `pip install riptorch` (the main channel).
class Riptorch < Formula
  desc "PyTorch-compatible Python library with exact results, for Homebrew's Python"
  homepage "https://riptidecompute.com"
  version "0.4.0"
  license :cannot_represent # free to use, no redistribution (see the wheel's LICENSE)

  depends_on :macos # Linux: pip install riptorch
  depends_on "python@3.15"

  # The wheels are binary (no sdist builds Riptorch), so the formula downloads the wheel itself, unzipped as is.
  # files.pythonhosted.org/packages/<python tag>/<letter>/<name>/<file> is PyPI's stable URL for an uploaded file.
  on_macos do
    on_arm do
      url "https://files.pythonhosted.org/packages/py3/r/riptorch/riptorch-0.4.0-py3-none-macosx_14_0_arm64.whl",
          using: :nounzip
      sha256 "47221a6a7e355cc21d22a80fcba81d2c057dff17f875c191c59147a0bc3b9100"
    end
    on_intel do
      url "https://files.pythonhosted.org/packages/py3/r/riptorch/riptorch-0.4.0-py3-none-macosx_11_0_x86_64.whl",
          using: :nounzip
      sha256 "7f7d9fd721f0c554f4157da888c9620c6da1b061a6f6cd6ec96f74416b71f98e"
    end
  end

  def python3
    formula_opt_bin("python@3.15")/"python3.15"
  end

  def site_dir
    var/"riptorch"/version.to_s/"site-packages"
  end

  # Homebrew rewrites the install names of every Mach-O file inside a keg ("fix install linkage"), which fails on
  # the wheel's dylibs (no header padding) and would change files that must stay byte-for-byte as shipped. So the
  # keg holds only the untouched .whl and a .pth file; post_install (which runs after that step) has pip install the
  # wheel into var/riptorch/<version>/site-packages, outside the keg, and the .pth puts it on python3.15's sys.path.
  def install
    wheel = Dir["riptorch-#{version}-*.whl"].first
    odie "no riptorch #{version} wheel in the download" if wheel.nil?
    pkgshare.install wheel
    (lib/"python3.15/site-packages/riptorch-homebrew.pth").write "#{site_dir}\n"
  end

  def post_install
    Dir[var/"riptorch/*"].each { |d| rm_r d if File.basename(d) != version.to_s }
    rm_r site_dir if site_dir.exist?
    site_dir.mkpath
    # --break-system-packages only lifts PEP 668's guard for this --target install into Homebrew's var
    system python3, "-m", "pip", "install", "--no-deps", "--no-index", "--no-compile", "--disable-pip-version-check",
           "--break-system-packages", "--target=#{site_dir}", *Dir[pkgshare/"riptorch-#{version}-*.whl"]
  end

  def caveats
    <<~EOS
      Riptorch is a Python library for Homebrew's Python 3.15:
        python3.15 -c "import riptorch as torch; print(torch.__version__)"
      For any other Python, a virtualenv, uv or conda:
        pip install riptorch
      The installed package lives in #{site_dir}:
      `brew uninstall riptorch` takes it off sys.path; delete that folder afterwards to reclaim the space.
    EOS
  end

  test do
    system python3, "-c", <<~PY
      import importlib.metadata as m
      import riptorch as torch
      assert m.version("riptorch") == "#{version}", m.version("riptorch")
      x = torch.tensor([1.0, 2.0, 3.0])
      print("riptorch", m.version("riptorch"), float((x * 2).sum()))
    PY
  end
end
