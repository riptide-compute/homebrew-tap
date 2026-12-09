# Riptide's Homebrew tap

> **Deprecated (9 December 2026).** Raya, Riptorch and the Riptide SDK are now available by licence or invitation: https://riptidecompute.com/access. Versions already installed keep working; this repository gets no new versions.

```sh
brew install riptide-compute/tap/raya
```

Raya, the programming language from [Riptide](https://riptidecompute.com): macOS (Apple silicon and Intel) and Linux (x64 and arm64, with Homebrew on Linux). Without Homebrew: `curl -fsSL https://riptidecompute.com/raya/install.sh | sh`.

```sh
brew install riptide-compute/tap/riptorch
python3.15 -c "import riptorch as torch; print(torch.__version__)"
```

Riptorch, the PyTorch-compatible library, for Homebrew's Python 3.15 on macOS (the PyPI wheel, installed unmodified). For any other Python, a virtualenv, uv or conda, use `pip install riptorch`.
