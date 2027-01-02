class Bunchou < Formula
  desc "Typesetting engine for Bunchou manuscripts"
  homepage "https://github.com/atsuki-seo/bunchou"
  version "0.1.0"
  license "MIT"

  on_macos do
    on_arm do
      url "https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-macos-arm64.tar.gz"
      sha256 "cc519b6b043320e713a5bea52195c84de8065a85033300676eed85dba2606f40"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-linux-x86_64.tar.gz"
      sha256 "5473cca583add9d97821384bfa1161e88856381015c237fd26d3d25dafbab380"
    end
    on_arm do
      url "https://github.com/atsuki-seo/bunchou/releases/download/v0.1.0/bunchou-linux-aarch64.tar.gz"
      sha256 "de71575666abf6040c929f0e5543c28ac462b228b3a46004933ab690c2b66304"
    end
  end

  def install
    libexec.install Dir["*"]
    bin.write_exec_script libexec/"bunchou"
  end

  test do
    assert_predicate libexec/"fonts/NotoSerifJP-Regular.otf", :exist?
    assert_predicate libexec/"Bunchou_BunchouCore.bundle", :exist?
    (testpath/"hello.bch").write <<~EOS
      ---
      title: Hello
      ---
      Hello world
    EOS
    system bin/"bunchou", testpath/"hello.bch", "-o", testpath/"hello.pdf"
    assert_predicate testpath/"hello.pdf", :exist?
  end
end
