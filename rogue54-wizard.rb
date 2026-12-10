class Rogue54Wizard < Formula
  desc "Rogue 5.4.5 with wizard mode, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v060/rogue-5.4.5jec-src.tar.gz"
  version "5.4.5jec.060"
  sha256 "59e9d2e88b2f8727b71332486c0ed1306b77868901a5ea8ef53e080e9680ad25"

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
