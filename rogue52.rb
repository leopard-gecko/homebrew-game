class Rogue52 < Formula
  desc "Rogue 5.2 with Japanese/English, color, and modern OS support"
  homepage "https://github.com/leopard-gecko/rogue_5.2_jec"
  url "https://github.com/leopard-gecko/rogue_5.2_jec/releases/download/v009/rogue52-src.tar.gz"
  sha256 "a807e3f997cdddd845faf7d917ccd628004281ffe4dbf95573b3d2c2d2b220e3"
  version "5.2.009"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue52
      --docdir=#{share}/doc/rogue52
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue52", "-s"
  end
end
