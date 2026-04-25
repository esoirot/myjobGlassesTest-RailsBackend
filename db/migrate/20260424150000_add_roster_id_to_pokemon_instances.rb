# frozen_string_literal: true

class AddRosterIdToPokemonInstances < ActiveRecord::Migration[8.1]
  def change
    add_reference :pokemon_instances, :roster, null: true, foreign_key: true
  end
end
