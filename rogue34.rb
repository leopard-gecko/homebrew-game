class Rogue34 < Formula
  desc "Reconstructed Rogue 3.4 with Japanese/English and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_3.4_jec"
  url "https://github.com/leopard-gecko/rogue_3.4_jec/releases/download/v005/rogue_3.4_jec-src.tar.gz"
  version "3.4.005"
  sha256 "6249a88c8eb78a340cc50b0b54d6cfd1281f137ee824e2b7785f6f7fd8ed15ef"

  def install
    system "make", "-C", "src", "install", "PREFIX=#{prefix}", "PROG=rogue34"
  end

  test do
    system "#{bin}/rogue34", "-s"
  end
end
