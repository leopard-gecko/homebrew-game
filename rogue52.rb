class Rogue52 < Formula
  desc "Rogue 5.2 with Japanese/English, color, and modern OS support"
  homepage "https://github.com/leopard-gecko/rogue_5.2_jec"
  url "https://github.com/leopard-gecko/rogue_5.2_jec/releases/download/v006/rogue52_006-src.tar.gz"
  sha256 "79b6bc376c8a3fba7452ba6b2793eb1edcfbc7fcd96c41ce435eb019a3451a6b"
  version "5.2.006"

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
