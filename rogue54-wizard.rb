class Rogue54Wizard < Formula
  desc "Rogue 5.4.5 with wizard mode, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v059/rogue-5.4.5jec-src.tar.gz"
  version "5.4.5jec.059"
  sha256 "c823ede65d5a5b2e4c0a614980a2d193925df86a872adbf6777cd327b5524d94"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue54-wizard
      --docdir=#{share}/doc/rogue54-wizard
      --save-file=rogue.save
      --score-file=rogue.scr
      --wizard
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue54-wizard", "-s"
  end
end
