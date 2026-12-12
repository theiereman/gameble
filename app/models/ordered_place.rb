# Where one row sits in an ordered relation, and its two neighbours, found in
# the database rather than by loading every id of the relation.
module OrderedPlace
  Place = Data.define(:position, :total, :previous, :next)

  def self.of(relation, id)
    row = relation.klass.with_connection { |connection| connection.select_one(sql(relation, connection.quote(Integer(id)))) }
    row && Place.new(position: row["position"], total: row["total"], previous: row["previous_id"], next: row["next_id"])
  end

  def self.sql(relation, id)
    <<~SQL.squish
      SELECT position, total, previous_id, next_id FROM (
        SELECT id, position, count(*) OVER () AS total,
          lag(id) OVER (ORDER BY position) AS previous_id, lead(id) OVER (ORDER BY position) AS next_id
        FROM unnest(ARRAY(#{relation.reselect(:id).to_sql})) WITH ORDINALITY AS ordered(id, position)
      ) placed
      WHERE id = #{id}
    SQL
  end
  private_class_method :sql
end
