module Game
  # The squad lines of the bell: an invitation still open, a removal of the last week, the leader's hidden name.
  module SquadNotices
    def self.call(player, now: Time.current)
      notices = SquadNotice.where(player_id: player.id, kind: %w[invitation removed name_hidden]).order(created_at: :desc, id: :desc).limit(BellItems::PER_KIND * 3).to_a
      invitations = SquadInvitation.waiting(now).includes(:squad).where(token: subjects(notices, "invitation")).index_by(&:token)
      squads = Squad.where(token: subjects(notices, "removed", "name_hidden")).index_by(&:token)
      inviters = Accounts::PlayerDirectory.call.where(id: invitations.values.map(&:inviter_id)).index_by(&:id)

      notices.filter_map { line(it, invitations:, squads:, inviters:, player:, now:) }.first(BellItems::PER_KIND)
    end

    def self.subjects(notices, *kinds) = notices.select { kinds.include?(it.kind) }.map(&:subject_token)
    private_class_method :subjects

    def self.line(notice, invitations:, squads:, inviters:, player:, now:)
      case notice.kind
      when "invitation"
        invitation = invitations[notice.subject_token] or return
        build(notice, invitation.squad, token: invitation.token, player:, inviter: inviters[invitation.inviter_id])
      when "removed"
        squad = squads[notice.subject_token]
        build(notice, squad, token: squad.token, player:) if squad && notice.created_at >= now - BellItems::FINISHED_FOR
      when "name_hidden"
        squad = squads[notice.subject_token]
        build(notice, squad, token: squad.token, player:, kind: name_line_kind(squad)) if squad && squad.leader_id == player.id && Squads::DisplayName.hidden?(squad) && !squad.dissolved?
      end
    end
    private_class_method :line

    def self.name_line_kind(squad) = squad.name_review == "confirmed" ? :name_refused : :name_hidden
    private_class_method :name_line_kind

    def self.build(notice, squad, token:, player:, inviter: nil, kind: notice.kind.to_sym)
      BellItems::SquadLine.new(kind:, token:, squad_token: squad.token, squad_name: Squads::DisplayName.for(squad, player), inviter:, noticed_at: notice.created_at)
    end
    private_class_method :build
  end
end
