class RogueDos < Formula
  desc "DOS Rogue 1.48 tribute with Japanese/English and color support"
  homepage "https://github.com/leopard-gecko/rogue_dos_tribute"
  url "https://github.com/leopard-gecko/rogue_dos_tribute/releases/download/v094/rogue_dos_tribute_jec-src.tar.gz"
  version "dos-1.4.8.jec.094"
  sha256 "e78f3904f00cf7031b64593b33d95bb19bb0d27eff442ce5e9ff6aa6be326ffa"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=rogue-dos
      --docdir=#{share}/doc/rogue-dos
    ]

    system "./configure", *args
    system "make", "install"
  end

  test do
    system "#{bin}/rogue-dos", "-s"
  end
end
