class Roguec2j < Formula
  desc "Rogue Clone II Japanese Edition 1.3, UTF-8 port for modern terminals"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3"
  url "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3/releases/download/v003/rogue_clone_ii_j_1.3-src.tar.gz"
  version "1.3.003"
  sha256 "163a7a9bea7e8b0fd211d84bb2481470321e29b10471a193fe881d61607f348f"

  def install
    args = %W[
      --prefix=#{prefix}
      --program=roguec2j
      --default-language=ja
      --docdir=#{share}/doc/roguec2j
    ]

    system "sh", "./configure", *args
    system "make", "install"
  end

  test do
    assert_predicate bin/"roguec2j", :executable?
    assert_path_exists share/"doc/roguec2j/README.md"
  end
end
