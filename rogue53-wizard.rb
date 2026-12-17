class Rogue53Wizard < Formula
  desc "Rogue 5.3 with wizard mode and Japanese/English support"
  homepage "https://github.com/leopard-gecko/rogue_5.3_jec"
  url "https://github.com/leopard-gecko/rogue_5.3_jec/releases/download/v003/rogue-5.3jec-src.tar.gz"
  version "5.3jec.003"
  sha256 "c50b82a68cce0b67ee09d8f39cf2d227f3e31a80470ecc73f5309f2bc3cb11b9"

  def install
    # MASTER enables the original wizard password handler. Use a separate
    # executable name while keeping the standard save and score filenames.
    system "make", "-C", "src",
           "JEC_TARGET=macos", "PROGRAM=rogue53-wizard",
           "BUILD_DIR=build/macos-wizard", "CPPFLAGS=-DMASTER",
           "SCOREFILE=rogue53.scr", "PREFIX=#{prefix}", "install"
  end

  test do
    system "#{bin}/rogue53-wizard", "-s"
  end
end
