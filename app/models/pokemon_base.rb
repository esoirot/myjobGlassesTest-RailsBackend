class PokemonBase < ApplicationRecord
  serialize :stats, coder: JSON
  serialize :types, coder: JSON

  scope :search_by_name,   ->(q) { q.present? ? where("name LIKE ?", "%#{q.downcase}%") : all }
  scope :filter_by_type,   ->(t) { t.present? ? where("type_names LIKE ?", "%#{t.downcase}%") : all }
  scope :filter_poke_id_gt, ->(v) { v.present? ? where("poke_id > ?", v.to_i) : all }
  scope :filter_poke_id_lt, ->(v) { v.present? ? where("poke_id < ?", v.to_i) : all }
  scope :filter_poke_id_eq, ->(v) { v.present? ? where(poke_id: v.to_i) : all }

  SORTABLE_COLUMNS = %w[poke_id name weight height].freeze
  SORTABLE_STATS   = %w[hp attack defense special-attack special-defense speed].freeze

  def self.apply_sort(field, direction)
    return order(:poke_id) if field.nil?
    dir = direction == "DESC" ? "DESC" : "ASC"

    if SORTABLE_COLUMNS.include?(field)
      order(Arel.sql("#{connection.quote_column_name(field)} #{dir}"))
    elsif SORTABLE_STATS.include?(field)
      order(Arel.sql(
        "(SELECT json_extract(je.value, '$.base_stat') " \
        "FROM json_each(stats) AS je " \
        "WHERE json_extract(je.value, '$.stat.name') = #{connection.quote(field)} " \
        "LIMIT 1) #{dir}"
      ))
    else
      order(:poke_id)
    end
  end
end
