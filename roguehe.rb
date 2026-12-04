class Roguehe < Formula
  desc "Rogue Hybrid Edition with selectable monster rules and Japanese/English support"
  homepage "https://github.com/leopard-gecko/rogue_hybrid_edition"
  url "https://github.com/leopard-gecko/rogue_hybrid_edition/releases/download/v002/rogue_hybrid_edition-002.tar.gz"
  version "108"
  revision 1
  sha256 "c55df10a6c209a5665cc640a561b29b2ab1a8b3a14695f96860074bd8569ee72"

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
