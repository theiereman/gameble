module BackOffice
  class ExceptionalCommunicationsController < BaseController
    rate_limit to: 30, within: 1.minute, only: %i[create update publish withdraw dismiss fallback]

    def index
      authorize [ :back_office, :exceptional_communications ], :index?
      @awaiting = Accounts::ExceptionalCommunications.awaiting_validation
      @communications = Accounts::ExceptionalCommunications.newest_first - @awaiting
      @fallbacks = fallback_offers
    end

    def fallback
      authorize [ :back_office, :exceptional_communications ], :fallback?

      result = Accounts::DraftFallbackCommunication.new.call(staff: current_player, event: params[:event].to_s)
      respond(result, Accounts::DraftFallbackCommunication, t(".drafted"))
    end

    def create
      authorize [ :back_office, :exceptional_communications ], :create?

      result = Accounts::CreateExceptionalCommunication.new.call(staff: current_player, published: params[:published] == "1", **writing_params)
      respond(result, Accounts::CreateExceptionalCommunication, t(".created"))
    end

    def update
      authorize [ :back_office, :exceptional_communications ], :update?

      result = Accounts::EditExceptionalCommunication.new.call(staff: current_player, communication:, **writing_params)
      respond(result, Accounts::EditExceptionalCommunication, t(".updated"))
    end

    def publish
      authorize [ :back_office, :exceptional_communications ], :publish?

      result = Accounts::PublishExceptionalCommunication.new.call(staff: current_player, communication:)
      respond(result, Accounts::PublishExceptionalCommunication, t(".published"))
    end

    def withdraw
      authorize [ :back_office, :exceptional_communications ], :withdraw?

      result = Accounts::WithdrawExceptionalCommunication.new.call(staff: current_player, communication:)
      respond(result, Accounts::WithdrawExceptionalCommunication, t(".withdrawn"))
    end

    def dismiss
      authorize [ :back_office, :exceptional_communications ], :dismiss?

      result = Accounts::DismissExceptionalCommunication.new.call(staff: current_player, communication:)
      respond(result, Accounts::DismissExceptionalCommunication, t(".dismissed"))
    end

    private
      FALLBACK_WINDOW = 14.days
      WRITING_FIELDS = %i[text_fr text_en starts_on ends_on repeat_every_days repeat_for_days repeat_until].freeze

      def writing_params
        WRITING_FIELDS.index_with { params[it] }
      end

      def fallback_offers
        recent_season_events.reject { Accounts::ExceptionalCommunications.drafted?(it) }
          .map { |event| { event:, **Accounts::AnnouncementEvents.fallback(event) } }
      end

      def recent_season_events
        season = Catalog::SeasonFacts.call.where(status: "published").where(published_at: FALLBACK_WINDOW.ago..).order(:number).last
        season ? [ Accounts::AnnouncementEvents.event("season_published", season.number) ] : []
      end

      def communication
        Accounts::ExceptionalCommunications.by_token(params[:token]) or raise ActiveRecord::RecordNotFound
      end

      def respond(result, operation, notice)
        if result.success?
          redirect_to back_office_exceptional_communications_path, notice:, status: :see_other
        else
          redirect_refused operation, result, back_office_exceptional_communications_path
        end
      end
  end
end
