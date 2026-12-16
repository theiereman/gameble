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
        build(notice, invitation.squad, token: invitation.token, inviter: inviters[invitation.inviter_id])
      when "removed"
        squad = squads[notice.subject_token]
        build(notice, squad, token: squad.token) if squad && notice.created_at >= now - BellItems::FINISHED_FOR
      when "name_hidden"
        squad = squads[notice.subject_token]
        build(notice, squad, token: squad.token) if squad && squad.leader_id == player.id && squad.name_review.in?(%w[flagged confirmed]) && !squad.dissolved?
      end
    end
    private_class_method :line

    def self.build(notice, squad, token:, inviter: nil)
      BellItems::SquadLine.new(kind: notice.kind.to_sym, token:, squad_token: squad.token, squad_name: Squads::DisplayName.call(squad), inviter:, noticed_at: notice.created_at)
    end
    private_class_method :build
  end
end
