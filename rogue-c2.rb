class RogueC2 < Formula
  desc "Rogue Clone II with Japanese/English switching and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_jec"
  url "https://github.com/leopard-gecko/rogue_clone_ii_jec/releases/download/v004/rogue_clone-ii.jec_src.tar.gz"
  version "clone-ii.jec.004"
  sha256 "c073541b21742d3c6c59168f5a2978d84b1a214d7fdd1091fe5ef4628b7d5cd8"

  def install
    system "sh", "./configure", "--prefix=#{prefix}", "--program=rogue-c2"
    system "make", "install"
  end

  test do
    assert_predicate bin/"rogue-c2", :executable?
    system "#{bin}/rogue-c2", "-s"
  end
end
