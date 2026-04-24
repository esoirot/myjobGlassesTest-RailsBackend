# frozen_string_literal: true

class MakePokemonBaseOptionalOnInstances < ActiveRecord::Migration[8.1]
  def change
    remove_foreign_key :pokemon_instances, :pokemon_bases
    change_column_null :pokemon_instances, :pokemon_base_id, true
    add_foreign_key :pokemon_instances, :pokemon_bases, column: :pokemon_base_id
  end
end
