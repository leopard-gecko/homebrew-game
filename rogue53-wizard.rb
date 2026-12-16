class Rogue53Wizard < Formula
  desc "Rogue 5.3 with wizard mode and Japanese/English support"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.3_jec/releases/download/v003/rogue-5.3jec-src.tar.gz"
  version "5.3jec.003"
  sha256 "c50b82a68cce0b67ee09d8f39cf2d227f3e31a80470ecc73f5309f2bc3cb11b9"

  def install
    system "make", "install", "PREFIX=#{prefix}",
           "PROGRAM=rogue53-wizard", "BUILD_DIR=build/macos-wizard",
           "CPPFLAGS=-DMASTER"
  end

  test do
    system "#{bin}/rogue53-wizard", "-s"
  end
end
