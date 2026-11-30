# The part of each group of a market list that one page of rows holds, the groups read one after the other.
# Every group comes on every page, so the screen holds each group's list from the first page and later pages only append to it.
module MarketRowPage
  Section = Data.define(:group, :rows, :following, :empty)

  def self.sections(groups, offset:, limit:)
    start = 0
    groups.map do |group, rows|
      from = (offset - start).clamp(0, rows.size)
      to = (offset + limit - start).clamp(0, rows.size)
      start += rows.size
      Section.new(group:, rows: rows[from...to], following: rows[to], empty: rows.empty?)
    end
  end
end
