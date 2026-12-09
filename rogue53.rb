class Rogue53 < Formula
  desc "Rogue 5.3 with Japanese/English support and modern terminal compatibility"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/rogue_5.3_jec/releases/download/v002/rogue-5.3jec-src.tar.gz"
  version "5.3jec.002"
  sha256 "b67d1f3b97feabcb49f26c361ec6422344135aaf2399c9e1486a4a3ee4686465"

  def install
    system "make", "install", "PREFIX=#{prefix}", "PROGRAM=rogue53"
  end

  test do
    system "#{bin}/rogue53", "-s"
  end
end
