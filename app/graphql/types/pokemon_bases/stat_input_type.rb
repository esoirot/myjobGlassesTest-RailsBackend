# frozen_string_literal: true

module Types
  module PokemonBases
    class StatInputType < Types::Bases::BaseInputObject
      argument :stat_name, String,  required: true,  description: "Stat name (e.g. hp, attack, defense)"
      argument :base_stat, Integer, required: true,   description: "Base stat value"
    end
  end
end
