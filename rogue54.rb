class Rogue54 < Formula
  desc "Rogue 5.4.5 with Japanese/English, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v061/rogue-5.4.5jec-src.tar.gz"
  version "5.4.5jec.061"
  sha256 "95d03dc9511a303b493227fe3f2acc3623c52b45641263d464d01be1f9a1bd5a"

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
