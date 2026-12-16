module Game
  # The squad lines of the bell: an invitation still open, a removal of the last week, the leader's hidden name, the war of the week and the result of the last.
  module SquadNotices
    def self.call(player, now: Time.current)
      notices = SquadNotice.where(player_id: player.id, kind: %w[invitation removed name_hidden war_started war_result]).order(created_at: :desc, id: :desc).limit(BellItems::PER_KIND * 3).to_a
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
      when "war_started"
        war_line(notice, player:, now:)
      when "war_result"
        result_line(notice, player:, now:)
      when "name_hidden"
        squad = squads[notice.subject_token]
        build(notice, squad, token: squad.token, player:, kind: name_line_kind(squad)) if squad && squad.leader_id == player.id && Squads::DisplayName.hidden?(squad) && !squad.dissolved?
      end
    end
    private_class_method :line

    def self.war_line(notice, player:, now:)
      war = SquadWar.running.where(ends_at: now..).find_by(token: notice.subject_token) or return
      own = SquadWarSide.find_by(id: SquadWarMember.where(player_id: player.id, starts_at: war.starts_at).select(:side_id)) or return
      rival = Squad.find(war.sides.where.not(id: own.id).pick(:squad_id))
      BellItems::SquadLine.new(kind: :war_started, token: war.token, squad_token: own.squad.token, squad_name: Squads::DisplayName.for(rival, player), inviter: nil, noticed_at: notice.created_at)
    end
    private_class_method :war_line

    def self.result_line(notice, player:, now:)
      return if notice.created_at < now - BellItems::FINISHED_FOR

      war = SquadWar.where(status: "settled").find_by(token: notice.subject_token) or return
      member = SquadWarMember.find_by(player_id: player.id, starts_at: war.starts_at) or return
      own, rival = war.sides.partition { it.id == member.side_id }.map(&:first)
      won = war.winner_side_id == own.id
      result = BellItems::WarResult.new(won:, ours: own.fronts_won, theirs: rival.fronts_won, decided_by: war.decided_by, capsule: won && member.left_at.nil?)
      BellItems::SquadLine.new(kind: :war_result, token: war.token, squad_token: own.squad.token, squad_name: Squads::DisplayName.for(rival.squad, player), inviter: nil, noticed_at: notice.created_at, result:)
    end
    private_class_method :result_line

    def self.name_line_kind(squad) = squad.name_review == "confirmed" ? :name_refused : :name_hidden
    private_class_method :name_line_kind

    def self.build(notice, squad, token:, player:, inviter: nil, kind: notice.kind.to_sym)
      BellItems::SquadLine.new(kind:, token:, squad_token: squad.token, squad_name: Squads::DisplayName.for(squad, player), inviter:, noticed_at: notice.created_at)
    end
    private_class_method :build
  end
end
