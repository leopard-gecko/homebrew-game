class RogueC2 < Formula
  desc "Rogue Clone II with Japanese/English switching and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_jec"
  url "https://github.com/leopard-gecko/rogue_clone_ii_jec/releases/download/v002/rogue_clone-ii.jec.001_src.tar.gz"
  version "clone-ii.jec.001"
  revision 1
  sha256 "b9e6f4c0526f79ff2cbfb38c40c638fc0ccd699ea22ac6004c6bbd2bbb5871fe"

  def install
    system "sh", "./configure", "--prefix=#{prefix}", "--program=rogue-c2"
    system "make", "install"
  end

  test do
    assert_predicate bin/"rogue-c2", :executable?
    system "#{bin}/rogue-c2", "-s"
  end
end
