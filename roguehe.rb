class Roguehe < Formula
  desc "Rogue Hybrid Edition with selectable monster rules and Japanese/English support"
  homepage "https://github.com/leopard-gecko/rogue_hybrid_edition"
  url "https://github.com/leopard-gecko/rogue_hybrid_edition/releases/download/v001/rogue_hybrid_edition-001.tar.gz"
  version "108"
  sha256 "4a77ab4c245b2407286d3bc0ff78fff178465b5baf50c9ff415b247ff81824ae"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=roguehe
      --docdir=#{share}/doc/roguehe
      --save-file=roguehe.save
      --score-file=roguehe.scr
    ]

    system "sh", "./configure", *args
    system "make", "install"
  end

  test do
    assert_predicate bin/"roguehe", :executable?
    system "#{bin}/roguehe", "-s"
  end
end
