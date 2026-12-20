class Rogue545Wizard < Formula
  desc "Rogue 5.4.5 with wizard mode, color, and macOS fixes"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.4.5_jec/releases/download/v062/rogue-5.4.5jec-src.tar.gz"
  version "5.4.5jec.062"
  sha256 "f98426b555ad16d8f58592883d6098ae54ec007c4af695fc87081de5280cc1c8"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue545-wizard
      --docdir=#{share}/doc/rogue545-wizard
      --save-file=rogue.save
      --score-file=rogue.scr
      --wizard
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue545-wizard", "-s"
  end
end
