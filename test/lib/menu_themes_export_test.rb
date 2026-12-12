require "test_helper"
require "open3"
require "tmpdir"

class MenuThemesExportTest < ActiveSupport::TestCase
  STYLESHEET = Rails.root.join("app/frontend/styles/menu-themes.css")

  test "the committed stylesheet matches the export script" do
    output, status = export("--check")

    assert_predicate status, :success?, output
  end

  test "every theme set has one rule, and the default theme has the only other one" do
    themes = STYLESHEET.read.scan(/^\[data-menu-theme="([^"]+)"\] \{$/).flatten

    assert_equal [ *Game::CardBackCatalog::THEME_KEYS, "default" ].sort, themes.sort
  end

  test "a second export changes nothing, not even the modification time; the check names a stylesheet that differs" do
    Dir.mktmpdir do |dir|
      sheet = File.join(dir, "menu-themes.css")
      export("--out", sheet)
      written = snapshot(sheet)

      output, status = export("--out", sheet)

      assert_predicate status, :success?, output
      assert_equal written, snapshot(sheet)

      File.write(sheet, "#{File.read(sheet)}\n")
      output, status = export("--check", "--out", sheet)

      assert_not_predicate status, :success?
      assert_match(/differs: .*menu-themes\.css/, output)
    end
  end

  test "the check fails on a missing stylesheet" do
    Dir.mktmpdir do |dir|
      output, status = export("--check", "--out", File.join(dir, "menu-themes.css"))

      assert_not_predicate status, :success?
      assert_match(/differs: .*menu-themes\.css/, output)
    end
  end

  private

  def export(*args)
    Open3.capture2e("node", "script/menu_themes/export.mjs", *args, chdir: Rails.root.to_s)
  end

  def snapshot(sheet)
    [ File.read(sheet), File.mtime(sheet).to_r ]
  end
end
