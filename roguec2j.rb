class Roguec2j < Formula
  desc "Rogue Clone II Japanese Edition 1.3, UTF-8 port for modern terminals"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3"
  url "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3/releases/download/v004/rogue_clone_ii_j_1.3-src.tar.gz"
  version "1.3.004"
  sha256 "2f63a8fd26da14338faed18d55fe978e77704ba44124423a92bd284e0d70b599"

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
