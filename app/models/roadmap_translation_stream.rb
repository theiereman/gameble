# The stream one open roadmap editor listens on for Claude's translation: it belongs to the administrator
# who opened the page and to that page alone, so an answer never fills another tab's form.
module RoadmapTranslationStream
  class << self
    def new_page = ReleaseNoteAssistantStream.new_page

    def page?(page) = ReleaseNoteAssistantStream.page?(page)

    def streamables(player, page) = [ "roadmap-translation", player.stream_key, page ]
  end
end
