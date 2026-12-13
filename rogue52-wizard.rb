class Rogue52Wizard < Formula
  desc "Rogue 5.2 with wizard mode, Japanese/English, and color"
  homepage "https://github.com/leopard-gecko/rogue_5.2_jec"
  url "https://github.com/leopard-gecko/rogue_5.2_jec/releases/download/v008/rogue52-src.tar.gz"
  version "5.2.008"
  sha256 "6b44a0f297d71cb6a9d737745aebb788599b4442533fae0be24f40484d545979"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue52-wizard
      --docdir=#{share}/doc/rogue52-wizard
      --savefile=rogue52.save
      --scorefile=rogue52.scr
      --enable-wizardmode
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue52-wizard", "-s"
  end
end
