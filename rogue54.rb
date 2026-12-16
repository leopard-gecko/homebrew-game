class Rogue54 < Formula
  desc "Rogue 5.4.5 with Japanese/English, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v062/rogue-5.4.5jec-src.tar.gz"
  version "5.4.5jec.062"
  sha256 "f98426b555ad16d8f58592883d6098ae54ec007c4af695fc87081de5280cc1c8"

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
