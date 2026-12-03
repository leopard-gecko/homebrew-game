class Roguec2j < Formula
  desc "Rogue Clone II Japanese Edition 1.3, UTF-8 port for modern terminals"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3"
  url "https://github.com/leopard-gecko/rogue_clone_ii_j_1.3/releases/download/v001/rogue_clone_ii_j_1.3-001.tar.gz"
  version "1.3.001"
  sha256 "fe4067c2c8ef5c66ac62bf5a823dfd514412f41277ba412f28dcdad4123fd0d1"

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
