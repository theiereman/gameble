module BackOffice
  class RoadmapsController < BaseController
    PREVIEW_ID = "roadmap-preview".freeze
    TRANSLATION_STATUS_ID = "roadmap-translation-status".freeze

    rate_limit to: 30, within: 1.minute, only: :update, name: "save"
    rate_limit to: 240, within: 1.minute, only: :preview, name: "preview"
    rate_limit to: 10, within: 1.minute, only: :translate, name: "claude"

    def show
      authorize [ :back_office, :roadmap ], :show?
      @draft = Catalog::RoadmapMilestones.call
      @preview_locale = preview_locale
    end

    def update
      authorize [ :back_office, :roadmap ], :update?
      @draft = sent_draft

      result = Catalog::SaveRoadmap.new.call(draft: @draft)
      if result.success?
        redirect_to back_office_roadmap_path, notice: t(".saved"), status: :see_other
      else
        @failure = Catalog::SaveRoadmap.failure_message(result.failure)
        @row_failures = row_failures(@draft)
        @preview_locale = preview_locale
        render :show, status: :unprocessable_content
      end
    end

    def preview
      authorize [ :back_office, :roadmap ], :preview?
      render turbo_stream: turbo_stream.update(PREVIEW_ID, RoadmapPreviewComponent.new(draft: sent_draft, locale: preview_locale))
    end

    def translate
      authorize [ :back_office, :roadmap ], :translate?
      page = params[:assistant_page]
      return translation_status(t("back_office.release_notes.assistant.failures.stale_page"), status: :unprocessable_content) unless RoadmapTranslationStream.page?(page)
      return translation_status(t(".nothing"), status: :unprocessable_content) if sent_draft.untranslated_wordings.empty?

      TranslateRoadmapJob.perform_later(RoadmapTranslationStream.streamables(current_player, page), sent_milestones, preview_locale)
      render turbo_stream: turbo_stream.update(TRANSLATION_STATUS_ID, partial: "back_office/release_notes/assistant_waiting",
        locals: { working: t("back_office.roadmaps.show.translating") })
    end

    private
      def translation_status(message, status: :ok)
        render turbo_stream: turbo_stream.update(TRANSLATION_STATUS_ID, message), status:
      end

      def sent_milestones
        sent = params[:milestones]
        sent.respond_to?(:to_unsafe_h) ? sent.to_unsafe_h : nil
      end

      def sent_draft
        Catalog::RoadmapDraft.from_form(sent_milestones)
      end

      def preview_locale
        sent = params[:preview_locale].to_s
        I18n.available_locales.map(&:to_s).include?(sent) ? sent : I18n.locale.to_s
      end

      def row_failures(draft)
        draft.refusals.transform_values { Catalog::SaveRoadmap.failure_message(it, limit: Catalog::RoadmapWording::LENGTH) }
      end
  end
end
