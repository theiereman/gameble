# What awaits a staff decision, composed from what each domain exposes: one item per report subject, one per squad name
# whether Claude flagged it, a player reported it or both, and one per tied pair not yet decided. The count is the number of items of the same call.
module StaffQueue
  Item = Data.define(:kind, :token, :text, :at, :name_key, :player, :tie) do
    def initialize(tie: nil, **) = super(tie:, **)

    def squad_name? = name_key.present?

    def set_name? = kind == :custom_set_reported
  end
  Queue = Data.define(:items) do
    def count = items.size
  end

  SQUAD_KINDS = { "flagged" => :squad_flagged, "unchecked" => :squad_unchecked }.freeze

  class << self
    def call
      reports = Accounts::PendingReports.rows(Accounts::PendingReports.subjects)
      reported_squads = reports.select { it.subject_kind == "squad_name" }
      names = Game::Squads::NamesAwaitingReview.call(reported_tokens: reported_squads.map(&:subject_token)).index_by(&:token)
      set_names = Game::CustomSetNames.call(reports.select { it.subject_kind == "custom_set_name" }.map(&:subject_token))

      items = names.values.map { name_item(it, reports: reported_squads) } + reports.filter_map { report_item(it, names:, set_names:) } + Game::Market::UndecidedTies.call.map { tie_item(it) }
      Queue.new(items: items.sort_by { [ it.at, it.token ] })
    end

    def count = call.count

    private

    def name_item(name, reports:)
      report_at = reports.find { it.subject_token == name.token }&.latest_at
      Item.new(kind: SQUAD_KINDS.fetch(name.review, :squad_reported), token: name.token, text: name.name, at: [ name.at, report_at ].compact.min || name.created_at,
        name_key: name.name_key, player: nil)
    end

    def tie_item(tie)
      Item.new(kind: :accounts_tied, token: "#{tie.account.token}-#{tie.other_account.token}", text: nil, at: tie.refreshed_at, name_key: nil, player: nil, tie:)
    end

    def report_item(row, names:, set_names:)
      case row.subject_kind
      when "squad_name"
        item(:squad_reported, row, token: row.subject_token) unless names.key?(row.subject_token)
      when "custom_set_name"
        item(:custom_set_reported, row, token: row.subject_token).with(text: set_names[row.subject_token]) if set_names.key?(row.subject_token)
      when "trade_message"
        item(:message_reported, row, token: row.subject_token)
      else
        item(row.counts["inappropriate_name"].positive? ? :username_reported : :profile_reported, row, token: row.player.token, player: row.player)
      end
    end

    def item(kind, row, token:, player: nil)
      Item.new(kind:, token:, text: row.subject_text, at: row.latest_at, name_key: nil, player:)
    end
  end
end
