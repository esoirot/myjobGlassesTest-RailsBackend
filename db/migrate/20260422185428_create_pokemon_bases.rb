class CreatePokemonBases < ActiveRecord::Migration[8.1]
  def change
    create_table :pokemon_bases do |t|
      t.integer :poke_id,    null: false
      t.string  :name,       null: false
      t.string  :slug,       null: false
      t.integer :weight,     null: false
      t.string  :image_url,  null: false
      t.text    :stats,      null: false
      t.text    :types,      null: false
      t.string  :type_names, null: false, default: ""

      t.timestamps
    end

    add_index :pokemon_bases, :poke_id,    unique: true
    add_index :pokemon_bases, :name,       unique: true
    add_index :pokemon_bases, :slug,       unique: true
    add_index :pokemon_bases, :type_names
  end
end
