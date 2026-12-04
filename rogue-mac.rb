class RogueMac < Formula
  desc "Terminal launcher for six standard Rogue editions with shared GUI preferences"
  homepage "https://leopard-gecko.github.io/jrogue/"
  url "https://github.com/leopard-gecko/homebrew-game/releases/download/vrogue-mac.058/rogue-mac-058.tar.gz"
  version "0.3.55"
  sha256 "9446d01cdfac3b939ecff23772e85128a1a6702d83254d26b59126f6fe00f74b"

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
    assert_match "rogue-mac 0.3.55", shell_output("#{bin}/rogue-mac --version")
  end
end
