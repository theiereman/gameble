require "test_helper"

class HtmlFixturesTest < ActiveSupport::TestCase
  HTML = <<~HTML
    <html><body>
      <p>outside</p>
      <div data-controller="demo" data-demo-token-value="3Hk9xQ2mZpL7vB4nR8tWc5Yd">
        <form><input type="hidden" name="authenticity_token" value="abc123random"></form>
        <time datetime="2026-12-09T19:33:41.654321Z"></time>
        <img src="/vite-test/assets/pixel-Dk3j9sLa.png" id="0a1b2c3d-0a1b-4c3d-8a1b-0a1b2c3d4e5f">
      </div>
    </body></html>
  HTML

  setup { @written = []; @directory = HtmlFixtures::DIRECTORY }
  teardown { @written.each { File.delete(it) if File.exist?(it) } }

  test "the root node is compared with its fixture once the random parts are normalised" do
    write_fixture("html_fixtures_demo", <<~EXPECTED)
      <div data-controller="demo" data-demo-token-value="TOKEN">
          <form><input type="hidden" name="authenticity_token" value="AUTHENTICITY_TOKEN"></form>
          <time datetime="TIME"></time>
          <img src="/assets/pixel.png" id="UUID">
        </div>
    EXPECTED

    assert_html_fixture("html_fixtures_demo", "[data-controller=demo]", html: HTML)
  end

  test "a markup that no longer matches its fixture fails" do
    write_fixture("html_fixtures_stale", "<div data-controller=\"demo\"></div>\n")

    assert_raises(Minitest::Assertion) { assert_html_fixture("html_fixtures_stale", "[data-controller=demo]", html: HTML) }
  end

  test "a missing fixture fails and says how to write it" do
    error = assert_raises(Minitest::Assertion) { assert_html_fixture("html_fixtures_absent", "[data-controller=demo]", html: HTML) }

    assert_includes error.message, "HTML_FIXTURES=write"
  end

  private

  def write_fixture(name, content)
    path = @directory.join("#{name}.html")
    FileUtils.mkdir_p(@directory)
    File.write(path, content)
    @written << path
  end
end
