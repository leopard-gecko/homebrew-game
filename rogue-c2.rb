class RogueC2 < Formula
  desc "Rogue Clone II with Japanese/English switching and modern terminal support"
  homepage "https://github.com/leopard-gecko/rogue_clone_ii_jec"
  url "https://github.com/leopard-gecko/rogue_clone_ii_jec/releases/download/v001/rogue_clone-ii.jec.001_src.zip"
  version "clone-ii.jec.001"
  sha256 "d9056a75df2135d238b6ae01069a29057a1b7c47719269a9eed8e35775c09103"

  def install
    system "sh", "./configure", "--prefix=#{prefix}", "--program=rogue-c2"
    # Keep the file names used by the existing GUI launcher, independently
    # of the installed executable name (rogue-c2).
    system "make", "install", "FILE_PREFIX=rogueclone2"
  end

  test do
    assert_predicate bin/"rogue-c2", :executable?
    system "#{bin}/rogue-c2", "-s"
  end
end
