class RogueC3 < Formula
  desc "Rogue Clone III with Japanese, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_clone_iii_jec/releases/download/v008/rogue-clone-iii-src.tar.gz"
  version "clone-iii.jec.008"
  sha256 "30b65ee3959928fb6247fdec2e5241740372e05bd4a914b9ee0d674c8e4dfd08"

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
