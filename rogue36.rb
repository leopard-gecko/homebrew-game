class Rogue36 < Formula
  desc "Rogue 3.6 with Japanese/English and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_3.6_jec"
  url "https://github.com/leopard-gecko/rogue_3.6_jec/releases/download/v009/rogue_3.6_jec-009.tar.gz"
  version "3.6.009"
  sha256 "5f554f7605b1924590134c1387ddda1a5d3de3cf7673c1c51347ed200601074c"

  def install
    system "./configure", "--prefix=#{prefix}", "--program=rogue36"
    system "make", "install"

    doc.install Dir["README*.md", "rogue_*.txt", "rogue_*.html", "LICENSE*"]
  end

  test do
    system "#{bin}/rogue36", "-s"
  end
end
