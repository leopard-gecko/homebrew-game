class RogueC3 < Formula
  desc "Rogue Clone III with Japanese, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_clone_iii_jec/releases/download/v007/rogue-clone-iii-src.tar.gz"
  version "clone-iii.jec.007"
  sha256 "7798d30dc2b112cea61b2232b94671fa28a87ca74a29dec0252ba576ad493194"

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
