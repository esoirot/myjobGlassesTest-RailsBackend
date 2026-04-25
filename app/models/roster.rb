# frozen_string_literal: true

class Roster < ApplicationRecord
  belongs_to :trainer
  has_many :pokemon_instances, dependent: :nullify

  MAX_MEMBERS = 6

  def add_pokemon(instance)
    if pokemon_instances.count >= MAX_MEMBERS
      errors.add(:base, "Roster is full (max #{MAX_MEMBERS} members)")
      raise ActiveRecord::RecordInvalid, self
    end
    instance.update!(roster: self)
  end

  def remove_pokemon(instance)
    return false unless instance.roster_id == id

    instance.update!(roster: nil)
    true
  end
end
