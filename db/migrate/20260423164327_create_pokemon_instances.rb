# frozen_string_literal: true

class CreatePokemonInstances < ActiveRecord::Migration[8.1]
  def change
    create_table :pokemon_instances do |t|
      t.references :pokemon_base, null: false, foreign_key: true
      t.string  :nickname
      t.integer :level, null: false, default: 1
      t.integer :exp,   null: false, default: 0

      t.timestamps
    end

    add_index :pokemon_instances, :level
    add_index :pokemon_instances, :nickname
  end
end
