require "shellwords"

class RogueGui < Formula
  desc "Rogue for macOS GUI launcher built locally with Homebrew Rogue editions"
  homepage "https://github.com/leopard-gecko/homebrew-game"
  url "https://github.com/leopard-gecko/homebrew-game/releases/download/v0.71/rogue-gui-0.71-src.tar.gz"
  version "0.71"
  sha256 "e9b26ba367863d37420d2f122d86856e9f18f0f0a597f81a0be05f3b59e25e89"
  depends_on :macos

  depends_on "leopard-gecko/game/rogue54"
  depends_on "leopard-gecko/game/rogue54-wizard"
  depends_on "leopard-gecko/game/rogue-c3"
  depends_on "leopard-gecko/game/rogue-dos"
  depends_on "leopard-gecko/game/rogue52-wizard"
  depends_on "leopard-gecko/game/rogue53-wizard"
  depends_on "leopard-gecko/game/rogue36"
  depends_on "leopard-gecko/game/rogue34"
  depends_on "leopard-gecko/game/rogue-c2"
  depends_on "leopard-gecko/game/roguec2j"
  depends_on "leopard-gecko/game/roguehe"

  def install
    # The internal names are the original GUI names. The actual executables
    # remain in their own Homebrew kegs and are reached via stable opt paths.
    dependencies = {
      "rogue"     => ["rogue54", "rogue54"],
      "rogue54"   => ["rogue54-wizard", "rogue54-wizard"],
      "rogue-c3"  => ["rogue-c3", "rogue-c3"],
      "rogue-dos" => ["rogue-dos", "rogue-dos"],
      "rogue52"   => ["rogue52-wizard", "rogue52-wizard"],
      "rogue53"   => ["rogue53-wizard", "rogue53-wizard"],
      "rogue36"   => ["rogue36", "rogue36"],
      "rogue34"   => ["rogue34", "rogue34"],
      "rogue-c2"  => ["rogue-c2", "rogue-c2"],
      "roguec2j"  => ["roguec2j", "roguec2j"],
      "roguehe"   => ["roguehe", "roguehe"],
    }
    game_map = buildpath/"homebrew-game-paths.tsv"
    game_map.write dependencies.map { |name, (formula, program)|
      "#{name}\t#{Formula["leopard-gecko/game/#{formula}"].opt_bin/program}"
    }.join("\n") + "\n"

    system "bash", "gui/homebrew/build-gui.sh", "homebrew-gui-build", game_map.to_s
    libexec.install "homebrew-gui-build/Rogue.app"
    bin.install "gui/homebrew/rogue-gui"
    inreplace bin/"rogue-gui", "@ROGUE_GUI_APP_PATH_SHELL@", Shellwords.escape((opt_libexec/"Rogue.app").to_s)
    doc.install "gui/docs/始めにお読みください.html", "gui/docs/運命の洞窟への案内書.html"
    doc.install "gui/docs/LICENSE"
  end

  def caveats
    <<~EOS
      Install the Finder launcher link (no existing app will be overwritten):
        rogue-gui setup

      The app itself remains under Homebrew's libexec directory. The setup
      command registers /Applications/Rogue.app if writable, otherwise
      ~/Applications/Rogue.app. You can also launch it with: rogue-gui
      See: rogue-gui --help
    EOS
  end

  test do
    assert_predicate libexec/"Rogue.app/Contents/MacOS/applet", :executable?
    assert_match "Rogue for macOS", shell_output("#{bin}/rogue-gui --help")
    assert_match "rogue-gui 0.71", shell_output("#{bin}/rogue-gui --version")
    system "/usr/bin/codesign", "--verify", "--deep", "--strict", "#{libexec}/Rogue.app"
  end
end
