class AddHeightToPokemonBases < ActiveRecord::Migration[8.1]
  def change
    add_column :pokemon_bases, :height, :integer, null: false, default: 0
  end
end
