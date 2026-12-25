class Rogue54Wizard < Formula
  desc "Rogue 5.4 with wizard mode, Japanese/English, and color"
  homepage "https://github.com/leopard-gecko/rogue_5.4_jec"
  url "https://github.com/leopard-gecko/rogue_5.4_jec/releases/download/v004/rogue-src.tar.gz"
  version "5.4jec.004"
  version_scheme 1
  sha256 "045a2b92ca9c9a99ab2b6b6b01cf7b003a624ce1e23f09401227805558b5e4ac"

  on_linux do
    depends_on "libxcrypt"
    depends_on "ncurses"
  end

  def install
    # Build with the standard data basename, and rename only the installed executable.
    system "make", "wizard", "PROGRAM=rogue", "FILEDIR=."
    bin.install "rogue" => "rogue54-wizard"
    doc.install "README_mac_linux_ja.md", "README_mac_linux_en.md",
                "rogue_ja.html", "rogue_en.html", "rogue_ja.txt", "rogue_en.txt", "LICENSE.TXT"
  end

  def caveats
    <<~EOS
      Rogue 5.4.5 save and score files are not compatible with this edition.
      Use a separate working directory for each version when launching directly.
      If using Rogue for macOS, update the launcher together with this Formula.
    EOS
  end

  test do
    system "#{bin}/rogue54-wizard", "-s"
    assert_predicate testpath/"rogue.scr", :file?
  end
end
