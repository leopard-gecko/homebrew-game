class Roguec2j < Formula
  desc "Rogue Clone II Japanese Edition 1.3, UTF-8 port for modern terminals"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3"
  url "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3/releases/download/v002/rogue_clone_ii_j_1.3-002.tar.gz"
  version "1.3.002"
  sha256 "6832f93f3dc5d2e2281836d363ecc998073dc8b6345a9356f4cc177ede9e2b4d"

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
