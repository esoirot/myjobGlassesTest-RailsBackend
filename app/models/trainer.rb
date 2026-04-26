# frozen_string_literal: true

class Trainer < ApplicationRecord
  has_one :roster, dependent: :destroy
  has_one_attached :image

  validates :name, presence: true

  after_create :create_roster!

  scope :search_by_name, ->(q) { q.present? ? where("name LIKE ?", "%#{q}%") : all }

  def total_roster_stats
    roster&.pokemon_instances&.sum(&:total_stats) || 0
  end

  SORTABLE_COLUMNS = %w[id name].freeze

  def self.apply_sort(field, direction)
    dir = direction.to_s.upcase == "DESC" ? "DESC" : "ASC"
    if SORTABLE_COLUMNS.include?(field.to_s)
      order(Arel.sql("trainers.#{connection.quote_column_name(field)} #{dir}"))
    else
      order("trainers.id ASC")
    end
  end
end
