# frozen_string_literal: true

module Types
  module PokemonBases
    class PokemonStatType < Types::Bases::BaseObject
      description "A single stat value for a Pokémon"

      field :name,      String,  null: false
      field :base_stat, Integer, null: false

      def name = object.dig("stat", "name")
    end
  end
end
