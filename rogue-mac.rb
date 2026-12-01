class RogueMac < Formula
  desc "Terminal launcher for six Rogue editions with shared GUI preferences"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/homebrew-game/releases/download/vrogue-mac.040/rogue-mac-040.tar.gz"
  version "0.3.37"
  sha256 "12b059bc55881a446abd5736de32bd86d7629bd944f30ff5b56103ec0ca682ba"

  depends_on :macos
  depends_on "leopard-gecko/game/rogue54"
  depends_on "leopard-gecko/game/rogue-c3"
  depends_on "leopard-gecko/game/rogue-dos"
  depends_on "leopard-gecko/game/rogue36"
  depends_on "leopard-gecko/game/rogue52"
  depends_on "leopard-gecko/game/rogue34"

  def install
    bin.install "rogue-mac"
    libexec.install "rogue-crt-tab.applescript"
    doc.install "README_rogue-mac.md", "README_rogue-mac_ja.md"
  end

  test do
    assert_match "Rogue for macOS", shell_output("#{bin}/rogue-mac --help")
    assert_match "rogue-mac 0.3.37", shell_output("#{bin}/rogue-mac --version")
  end
end
