class RogueC2 < Formula
  desc "Rogue Clone II with Japanese/English switching and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_jec"
  url "https://github.com/leopard-gecko/rogue_clone_ii_jec/releases/download/v003/rogue_clone-ii.jec.001_src.tar.gz"
  version "clone-ii.jec.001"
  revision 2
  sha256 "5bfd4ee8cbbaa6848b28f741773402b4fe43cc1abe4970b4bb3f9296382086ce"

  def install
    system "sh", "./configure", "--prefix=#{prefix}", "--program=rogue-c2"
    system "make", "install"
  end

  test do
    assert_predicate bin/"rogue-c2", :executable?
    system "#{bin}/rogue-c2", "-s"
  end
end
