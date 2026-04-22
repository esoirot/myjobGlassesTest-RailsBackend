class PokemonBase < ApplicationRecord
  serialize :stats, coder: JSON
  serialize :types, coder: JSON

  scope :search_by_name, ->(q) { q.present? ? where("name LIKE ?", "%#{q.downcase}%") : all }
  scope :filter_by_type, ->(t) { t.present? ? where("type_names LIKE ?", "%#{t.downcase}%") : all }
end
