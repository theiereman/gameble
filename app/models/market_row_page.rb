# The part of each group of a market list that one page of rows holds, the groups read one after the other.
# A section opens its group when the group's first row falls on the page; a group kept on screen while empty
# falls where its first row would, or on the last page.
module MarketRowPage
  Section = Data.define(:group, :rows, :opens, :following)

  def self.sections(groups, offset:, limit:, last_page:, keep_empty: false)
    start = 0
    groups.filter_map do |group, rows|
      first = start
      start += rows.size
      next empty_section(group, first, offset:, limit:, last_page:) if rows.empty? && keep_empty

      from = (offset - first).clamp(0, rows.size)
      to = (offset + limit - first).clamp(0, rows.size)
      Section.new(group:, rows: rows[from...to], opens: from.zero?, following: rows[to]) if to > from
    end
  end

  def self.empty_section(group, first, offset:, limit:, last_page:)
    Section.new(group:, rows: [], opens: true, following: nil) if first >= offset && (first < offset + limit || last_page)
  end
  private_class_method :empty_section
end
