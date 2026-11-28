class Terminersi < Formula
  desc "Play Othello in the terminal"
  homepage "https://github.com/econanringo/Terminersi"
  url "https://raw.githubusercontent.com/econanringo/Terminersi/main/main.sh"
  version "0.1.0"
  sha256 "ff125691abc7372ab3e13e1ef2698228c06cd6370aa9b8d7a609b2abb3d30cb5"
  license "MIT"
  head "https://github.com/econanringo/Terminersi.git", branch: "main"

  def install
    bin.install "main.sh" => "terminersi"
  end

  test do
    assert_predicate bin/"terminersi", :executable?
    system "bash", "-n", bin/"terminersi"
  end
end
