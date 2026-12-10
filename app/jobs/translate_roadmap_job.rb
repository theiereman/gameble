# Asks Claude for the English of the roadmap lines that have none, outside the web request, then sends the
# answer, or why there is none, to the editor page that asked.
class TranslateRoadmapJob < ApplicationJob
  queue_as :external

  rescue_from(StandardError) do |error|
    answer(arguments.first, "translation_failure")
    raise error
  end

  def perform(stream, milestones, preview_locale)
    draft = Catalog::RoadmapDraft.from_form(milestones)
    translations = translate(draft.untranslated_wordings)
    return answer(stream, "translation_failure") unless translations

    answer(stream, "translated", draft:, translations:, preview_locale:)
  end

  private

  def translate(wordings)
    Accounts::TranslateRoadmapWordings.new.call(wordings:, length: Catalog::RoadmapWording::LENGTH).value_or(nil)
  end

  def answer(stream, partial, **locals)
    content = ApplicationController.render(partial: "back_office/roadmaps/#{partial}", formats: [ :turbo_stream ], locals:)
    Turbo::StreamsChannel.broadcast_stream_to(*stream, content:)
  end
end
