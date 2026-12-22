module Game
  module CustomSetAuthors
    HIDDEN = :hidden

    def self.call(viewer, owner, tokens)
      return {} if tokens.empty?

      author_ids = CustomSet.where(token: tokens).where.not(original_token: nil).pluck(:token, :original_author_id).to_h
      authors = Accounts::PlayerDirectory.call.where(id: author_ids.values.compact.uniq).index_by(&:id)
      author_ids.reject { |_token, id| id == owner.id }.transform_values { shown(viewer, authors[it]) }
    end

    def self.shown(viewer, author)
      ProfileAccess.visible?(viewer, author, staff_sees_all: false) ? author : HIDDEN
    end
    private_class_method :shown
  end
end
