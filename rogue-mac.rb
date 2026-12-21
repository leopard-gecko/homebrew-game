class RogueMac < Formula
  desc "Terminal launcher for six standard Rogue editions with shared GUI preferences"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/homebrew-game/releases/download/v0.74/rogue-mac-0.74.tar.gz"
  version "0.74"
  sha256 "3e4439d33c9e7b1de917e605abb21cc4b7bfac6cd23ca4b99bd480650306adf9"
  depends_on :macos
  depends_on "leopard-gecko/game/rogue54"
  depends_on "leopard-gecko/game/rogue-c3"
  depends_on "leopard-gecko/game/rogue-dos"
  depends_on "leopard-gecko/game/rogue36"
  depends_on "leopard-gecko/game/rogue52-wizard"
  depends_on "leopard-gecko/game/rogue34"

  def install
    bin.install "rogue-mac"
    libexec.install "rogue-crt-tab.applescript"
    doc.install "README_rogue-mac.md", "README_rogue-mac_ja.md"
  end

  test do
    assert_match "Rogue for macOS", shell_output("#{bin}/rogue-mac --help")
    assert_match "rogue-mac 0.74", shell_output("#{bin}/rogue-mac --version")
  end
end
