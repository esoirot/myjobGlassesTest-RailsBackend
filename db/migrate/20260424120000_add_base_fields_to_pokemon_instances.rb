# frozen_string_literal: true

class AddBaseFieldsToPokemonInstances < ActiveRecord::Migration[8.1]
  def change
    add_column :pokemon_instances, :poke_id,    :integer
    add_column :pokemon_instances, :name,        :string
    add_column :pokemon_instances, :slug,        :string
    add_column :pokemon_instances, :height,      :integer
    add_column :pokemon_instances, :weight,      :integer
    add_column :pokemon_instances, :image_url,   :string
    add_column :pokemon_instances, :stats,       :text
    add_column :pokemon_instances, :types,       :text
    add_column :pokemon_instances, :type_names,  :string, default: ""
  end
end
