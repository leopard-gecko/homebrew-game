class Rogue54 < Formula
  desc "Rogue 5.4.5 with Japanese/English, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v058/rogue-5.4.5jec.058-src.tar.gz"
  version "5.4.5jec.058"
  sha256 "07530ad87df1f0e90134a808a1e49e0b95e49a53bc12812d0ace8485b6e3ad3f"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue54
      --docdir=#{share}/doc/rogue54
      --save-file=rogue.save
      --score-file=rogue.scr
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue54", "-s"
  end
end
