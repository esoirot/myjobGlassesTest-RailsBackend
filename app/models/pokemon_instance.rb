# frozen_string_literal: true

class PokemonInstance < ApplicationRecord
  belongs_to :pokemon_base, optional: true
  belongs_to :roster, optional: true
  has_one_attached :custom_artwork

  serialize :stats, coder: JSON
  serialize :types, coder: JSON

  # Own-field scopes
  scope :search_by_nickname,   ->(q) { q.present? ? where("nickname LIKE ?", "%#{q}%") : all }
  scope :filter_level_gt,      ->(v) { v.present? ? where("level > ?", v.to_i) : all }
  scope :filter_level_lt,      ->(v) { v.present? ? where("level < ?", v.to_i) : all }
  scope :not_in_any_roster,    ->(v) { v ? where(roster_id: nil) : all }

  # Filters that check the instance's own field first (COALESCE), then fall back to pokemon_base.
  # Each scope adds a LEFT JOIN when the filter is active.
  scope :search_by_base_name, ->(q) {
    q.present? ? left_joins(:pokemon_base).where(
      "COALESCE(pokemon_instances.name, pokemon_bases.name) LIKE ?", "%#{q}%"
    ) : all
  }
  scope :search_name_or_nickname, ->(q) {
    q.present? ? left_joins(:pokemon_base).where(
      "COALESCE(pokemon_instances.name, pokemon_bases.name) LIKE :q OR pokemon_instances.nickname LIKE :q",
      q: "%#{q}%"
    ) : all
  }
  scope :filter_by_type, ->(t) {
    t.present? ? left_joins(:pokemon_base).where(
      "COALESCE(NULLIF(pokemon_instances.type_names, ''), pokemon_bases.type_names) LIKE ?", "%#{t}%"
    ) : all
  }
  scope :filter_poke_id_gt, ->(v) {
    v.present? ? left_joins(:pokemon_base).where(
      "COALESCE(pokemon_instances.poke_id, pokemon_bases.poke_id) > ?", v.to_i
    ) : all
  }
  scope :filter_poke_id_lt, ->(v) {
    v.present? ? left_joins(:pokemon_base).where(
      "COALESCE(pokemon_instances.poke_id, pokemon_bases.poke_id) < ?", v.to_i
    ) : all
  }

  SORTABLE_OWN_COLUMNS  = %w[level nickname exp].freeze
  SORTABLE_BASE_COLUMNS = %w[poke_id name weight height].freeze
  SORTABLE_BASE_STATS   = %w[hp attack defense special-attack special-defense speed].freeze

  def custom?
    pokemon_base_id.nil?
  end

  def total_stats
    computed_stats.sum { |s| s["base_stat"] }
  end

  # Returns the stats array to use for computation: own stats if set, else pokemon_base stats, else [].
  def effective_stats
    self.stats.nil? ? (pokemon_base&.stats || []) : self.stats
  end

  def computed_stats
    base_stats = effective_stats
    return [] if base_stats.blank?
    total_base = base_stats.sum { |s| s["base_stat"] }
    base_stats.map do |stat|
      base   = stat["base_stat"]
      growth = ((level - 1) * (base / 50.0 + total_base / 100.0)).floor
      { "stat" => stat["stat"], "base_stat" => base + growth }
    end
  end

  def self.apply_sort(field, direction)
    dir = direction.to_s.upcase == "DESC" ? "DESC" : "ASC"
    if SORTABLE_OWN_COLUMNS.include?(field)
      order(Arel.sql("pokemon_instances.#{connection.quote_column_name(field)} #{dir}"))
    elsif SORTABLE_BASE_COLUMNS.include?(field)
      col = connection.quote_column_name(field)
      left_joins(:pokemon_base)
        .order(Arel.sql("COALESCE(pokemon_instances.#{col}, pokemon_bases.#{col}) #{dir}"))
    elsif SORTABLE_BASE_STATS.include?(field)
      left_joins(:pokemon_base).order(Arel.sql(
        "(SELECT json_extract(je.value, '$.base_stat') " \
        "FROM json_each(COALESCE(pokemon_instances.stats, pokemon_bases.stats)) AS je " \
        "WHERE json_extract(je.value, '$.stat.name') = #{connection.quote(field)} LIMIT 1) #{dir}"
      ))
    else
      order("pokemon_instances.level ASC")
    end
  end
end
