require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/claude_writer_stubs"
require_relative "../../../app/domains/accounts/test/support/release_note_stubs"

module BackOffice
  # A job asks Claude to fill the English of the roadmap lines that have none, from their French, without saving.
  class RoadmapTranslationTest < ActionDispatch::IntegrationTest
    include SteamSignIn
    include ClaudeWriterStubs
    include ActiveJob::TestHelper
    include ActionCable::TestHelper
    include ReleaseNoteStubs

    TURBO_STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze
    PAGE = "0f1e2d3c-4b5a-4968-8776-a5b4c3d2e1f0".freeze

    setup { sign_in(accounts_players(:administrator)) }

    def row(french, english, **stories)
      { "wording_fr" => french, "wording_en" => english, "status" => "to_come", "shown" => "1", "stories" => stories }
    end

    def form
      { preview_locale: "en", milestones: {
        "m1" => row("Les échanges", "", "s1" => row("Proposer un échange", ""), "s2" => row("Annuler", "Cancel")),
        "m2" => row("", "") } }
    end

    test "the editor offers to translate with a key, and says Claude's help is off without one" do
      with_anthropic_key
      get back_office_roadmap_path(locale: :fr)
      assert_select "button[formaction='/fr/back-office/roadmap/translate']", "Traduire en anglais les lignes vides"
      assert_select "turbo-cable-stream-source[signed-stream-name]"
      assert RoadmapTranslationStream.page?(css_select("input[type=hidden][name=assistant_page]").sole["value"])

      without_anthropic_key
      get back_office_roadmap_path(locale: :fr)
      assert_select "button[formaction$=translate]", false
      assert_select "[data-claude-writer-missing]"
    end

    test "translating answers at once with a waiting status and leaves Claude to a job" do
      stubbing_wording_translations(->(*, **) { flunk "Claude is asked in the request" }) do
        post translate_back_office_roadmap_path(locale: :fr), params: form.merge(assistant_page: PAGE), headers: TURBO_STREAM
      end

      assert_response :success
      assert_select "turbo-stream[action=update][target=roadmap-translation-status] [data-claude-writer-waiting]", /Claude traduit/
      job = enqueued_jobs.select { it[:job] == TranslateRoadmapJob }.sole
      stream, milestones, preview_locale = ActiveJob::Arguments.deserialize(job[:args])
      assert_equal RoadmapTranslationStream.streamables(accounts_players(:administrator), PAGE), stream
      assert_equal "Les échanges", milestones.dig("m1", "wording_fr")
      assert_equal "en", preview_locale
    end

    test "only the lines with French and no English go to Claude, and come back into their fields and the preview" do
      sent = nil
      translate = lambda do |wordings, length:|
        sent = [ wordings, length ]
        { "m1" => "Trades", "s1" => "Offer a trade" }
      end
      stubbing_wording_translations(translate) do
        TranslateRoadmapJob.perform_now(RoadmapTranslationStream.streamables(accounts_players(:administrator), PAGE), form[:milestones], "en")
      end

      assert_equal [ { "m1" => "Les échanges", "s1" => "Proposer un échange" }, 200 ], sent
      stream = broadcasts(RoadmapTranslationStream.streamables(accounts_players(:administrator), PAGE).then { Turbo::StreamsChannel.send(:stream_name_from, it) }).sole
      html = Nokogiri::HTML.fragment(JSON.parse(stream))
      assert html.at_css("turbo-stream[action=replace][target=roadmap-milestone-m1-wording-en] input[name='milestones[m1][wording_en]'][value=Trades]")
      assert html.at_css("turbo-stream[action=replace][target=roadmap-story-s1-wording-en] input[name='milestones[m1][stories][s1][wording_en]'][value='Offer a trade']")
      assert_nil html.at_css("turbo-stream[target=roadmap-story-s2-wording-en]")
      assert_match(/Trades/, html.at_css("turbo-stream[target=roadmap-preview]").to_s)
      assert_match(/Claude translated 2 lines/, html.at_css("turbo-stream[target=roadmap-translation-status]").to_s)
    end

    test "nothing to translate says so and asks no job; no answer from Claude says so on the stream and changes no field" do
      complete = { milestones: { "m1" => row("Les échanges", "Trades") }, assistant_page: PAGE }
      post translate_back_office_roadmap_path(locale: :en), params: complete, headers: TURBO_STREAM
      assert_response :unprocessable_content
      assert_select "turbo-stream[target=roadmap-translation-status]", /nothing to translate/
      assert_no_enqueued_jobs(only: TranslateRoadmapJob)

      stream = RoadmapTranslationStream.streamables(accounts_players(:administrator), PAGE)
      stubbing_wording_translations(->(*, **) { nil }) do
        TranslateRoadmapJob.perform_now(stream, form[:milestones], "en")
      end
      html = Nokogiri::HTML.fragment(JSON.parse(broadcasts(Turbo::StreamsChannel.send(:stream_name_from, stream)).sole))
      assert_match(/Claude could not answer/, html.at_css("turbo-stream[target=roadmap-translation-status]").to_s)
      assert_nil html.at_css("turbo-stream[action=replace]")
    end

    test "a page from before the answers came by stream is asked to reload" do
      post translate_back_office_roadmap_path(locale: :en), params: form.merge(assistant_page: ""), headers: TURBO_STREAM

      assert_response :unprocessable_content
      assert_select "turbo-stream[target=roadmap-translation-status]", /Reload it, then ask Claude again/
      assert_no_enqueued_jobs(only: TranslateRoadmapJob)
    end

    test "only an administrator asks Claude to translate the roadmap" do
      sign_in(accounts_players(:moderator))
      post translate_back_office_roadmap_path(locale: :en), params: form, headers: TURBO_STREAM
      assert_response :forbidden
    end
  end
end
