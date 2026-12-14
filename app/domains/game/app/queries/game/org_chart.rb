module Game
  module OrgChart
    Chart = Data.define(:committee, :columns, :unposted, :active_count) do
      def posted_count = active_count - unposted.size
    end
    Column = Data.define(:service, :total, :posted, :groups)
    Group = Data.define(:grade, :members)
    Member = Data.define(:player, :figure, :shown, :me)
    Post = Data.define(:title, :service, :race)
    Place = Data.define(:title, :service, :figure, :total, :race) do
      def share = total.positive? ? (100 * figure).fdiv(total).round : 0
    end

    def self.call(viewer, now: Time.current)
      players = Accounts::PlayerDirectory.call.where(id: DailyBonusClaim.of_active_members(now).select(:player_id)).order(:id).to_a
      titles = WornTitle.held_titles(players, now:)
      friends = FriendsOf.call(viewer).to_set(&:id)
      from = Catalog::PublishedSeason.call&.published_at
      figures = SeatRace.call(from:, to: now, grade: Services::GRADES.first.grade).transform_values { |standings| standings.to_h { [ it.player_id, it.figure ] } }
      member = ->(player, figure = nil) { Member.new(player, figure, ProfileAccess.visible?(viewer, player, friends:), player == viewer) }
      posts = players.filter_map { |player| [ player, titles[player.id] ] if titles[player.id].is_a?(WornTitle::Post) }
      seated = titles.values.grep(WornTitle::Seat).map(&:service).tally
      totals = ServiceFigures.totals(from:, to: now)
      columns = Services::KEYS.map do |service|
        members = posts.select { |_, post| post.service == service }.map { |player, post| [ post.grade, member.call(player, figures[service].fetch(player.id, 0)) ] }
        Column.new(service, totals.fetch(service), members.size + seated.fetch(service, 0), groups(members))
      end
      Chart.new(committee(viewer), columns, players.reject { titles.key?(it.id) }.map(&member), players.size)
    end

    def self.post(player, now: Time.current)
      return unless player

      title = WornTitle.held(player, now:).post
      return Post.new(nil, nil, nil) unless title

      service = title.service
      grade = title.is_a?(WornTitle::Post) ? title.grade : ServiceGrade.where(player_id: player.id, service:).pick(:grade)
      Post.new(title, service, OwnMetrics::Race.for(player, WornTitle::Post.new(service, grade), now:, dormant: false))
    end

    def self.place(player, now: Time.current)
      post = post(player, now:)
      return unless post
      return Place.new(nil, nil, 0, 0, nil) unless post.title

      service = post.service
      from = Catalog::PublishedSeason.call&.published_at
      standing = SeatRace.call(from:, to: now, service:, grade: Services::GRADES.first.grade).fetch(service).find { it.player_id == player.id }
      Place.new(post.title, service, standing&.figure || 0, ServiceFigures.totals(from:, to: now, services: [ service ]).fetch(service), post.race)
    end

    def self.groups(members)
      members.group_by(&:first).sort_by { |grade, _| -grade }
        .map { |grade, pairs| Group.new(grade, pairs.map(&:last).sort_by { [ -it.figure, it.player.id ] }) }
    end

    def self.committee(viewer)
      Committee.call(ServiceSeat.maximum(:season_number), viewer:).presence ||
        Services::KEYS.map { Committee::Member.new(service: it, player: nil, held: false) }
    end
    private_class_method :groups, :committee
  end
end
