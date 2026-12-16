class RogueC2 < Formula
  desc "Rogue Clone II with Japanese/English switching and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_jec"
  url "https://github.com/leopard-gecko/rogue_clone_ii_jec/releases/download/v005/rogue_clone-ii.jec_src.tar.gz"
  version "clone-ii.jec.005"
  sha256 "57c4a4acb1b3aef7e1e94913cf1e71e333599897de888cf52a8a19ce40fa7225"

  def install
    system "sh", "./configure", "--prefix=#{prefix}", "--program=rogue-c2"
    system "make", "install"
  end

  test do
    assert_predicate bin/"rogue-c2", :executable?
    system "#{bin}/rogue-c2", "-s"
  end
end
