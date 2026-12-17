class Rogue53Wizard < Formula
  desc "Rogue 5.3 with wizard mode and Japanese/English support"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.3_jec/releases/download/v004/rogue-5.3jec-src.tar.gz"
  version "5.3jec.004"
  sha256 "d1965d3d27ecdcc94370cf091b7b670b7dc1d86beed740e7fe88cdd9c0057199"

  def install
    system "make", "install", "PREFIX=#{prefix}",
           "PROGRAM=rogue53-wizard", "BUILD_DIR=build/macos-wizard",
           "CPPFLAGS=-DMASTER"
  end

  test do
    system "#{bin}/rogue53-wizard", "-s"
  end
end
