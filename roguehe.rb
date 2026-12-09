class Roguehe < Formula
  desc "Rogue Hybrid Edition with selectable monster rules and Japanese/English support"
  homepage "https://github.com/leopard-gecko/rogue_hybrid_edition"
  url "https://github.com/leopard-gecko/rogue_hybrid_edition/releases/download/v003/rogue_hybrid_edition-src.tar.gz"
  version "0.003"
  version_scheme 1
  sha256 "69ecd4c03a03400dc7e70aa3a05a17296a9e2dba27240db3eca86043dbe96cf4"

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
