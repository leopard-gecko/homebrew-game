class RogueC3 < Formula
  desc "Rogue Clone III with Japanese, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_clone_iii_jec/releases/download/v006/rogue-clone-iii-src.tar.gz"
  version "clone-iii.jec.006"
  sha256 "6cf388450d3cecfb8932cf3cd8ed7e160c678ba38c077ee1ada61e55f423ea1d"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue-c3
      --docdir=#{share}/doc/rogue-c3
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue-c3", "-s"
  end
end
