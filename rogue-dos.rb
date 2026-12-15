class RogueDos < Formula
  desc "DOS Rogue 1.48 tribute with Japanese/English and color support"
  homepage "https://github.com/leopard-gecko/rogue_dos_tribute"
  url "https://github.com/leopard-gecko/rogue_dos_tribute/releases/download/v095/rogue_dos_tribute_jec-src.tar.gz"
  version "dos-1.4.8.jec.095"
  sha256 "d41bcf18e7c6d74dcb4529b557a0ac6a1a46610ccf90b5708bf7482e88481cfe"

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
