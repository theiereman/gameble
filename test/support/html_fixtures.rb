require "nokogiri"

# The server markup a Stimulus controller is mounted on in a vitest test: the root node matching a selector, with what
# changes from one run to the next normalised, compared with test/frontend_fixtures/<name>.html.
# HTML_FIXTURES=write rewrites the file; a markup change that a fixture does not follow fails the test.
module HtmlFixtures
  DIRECTORY = Rails.root.join("test/frontend_fixtures")
  RECORD_TOKEN = /\b[1-9A-HJ-NP-Za-km-z]{24}\b/
  UUID = /\b\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\b/
  ISO_TIME = /\b\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z\b/
  ASSET_PATH = %r{/vite(?:-test)?/assets/([\w-]+?)-[\w-]{8}(\.\w+)}

  def assert_html_fixture(name, selector, html: response.body)
    root = Nokogiri::HTML5(html).at_css(selector)
    assert root, "no node matches #{selector} in the markup"

    expected = normalise_html_fixture(root)
    path = DIRECTORY.join("#{name}.html")
    if ENV["HTML_FIXTURES"] == "write"
      FileUtils.mkdir_p(DIRECTORY)
      File.write(path, expected)
    else
      assert path.exist?, "no fixture #{path.relative_path_from(Rails.root)}; write it with HTML_FIXTURES=write bin/rails test <file>"
      assert_equal path.read, expected, "the markup differs from #{path.relative_path_from(Rails.root)}; regenerate it with HTML_FIXTURES=write bin/rails test <file>"
    end
  end

  private

  def normalise_html_fixture(root)
    root.css('input[name="authenticity_token"]').each { it["value"] = "AUTHENTICITY_TOKEN" }
    root.css("[data-controller~=listing-clock]").each { it["data-listing-clock-seconds-value"] = "SECONDS" }
    root.css("[data-controller~=duel-lanes-clock]").each { it["data-duel-lanes-clock-seconds-value"] = "45" }
    root.css("[data-duel-lanes-link-target=friend]").each do |line|
      line["data-seconds"] = "60"
      line.at_css(".lanes-score__left").content = "60 s"
    end
    root.css("[data-csrf-token]").each { it["data-csrf-token"] = "AUTHENTICITY_TOKEN" }
    root.css("turbo-cable-stream-source").each { it["signed-stream-name"] = "SIGNED_STREAM_NAME" }
    root.css("[data-controller~=service-note]").each do |note|
      note["data-service-note-note-value"] = "NOTE"
      note.delete("data-service-note-seen-url-value")
      note.at_css(".service-note__title").content = "MEMO"
      note.at_css(".service-note__text").content = "DIRECTION MESSAGE"
    end
    root.css(".brotherhood-panel__age").each { it.content = "AGE" }
    root.css("[data-hub-fold-remember-value]").each { it["data-hub-fold-remember-value"] = it["data-hub-fold-remember-value"].sub(/\d{4}-\d{2}-\d{2}/, "DATE") }
    root.to_html.gsub(ASSET_PATH, '/assets/\1\2').gsub(UUID, "UUID").gsub(ISO_TIME, "TIME").gsub(RECORD_TOKEN, "TOKEN").rstrip + "\n"
  end
end
