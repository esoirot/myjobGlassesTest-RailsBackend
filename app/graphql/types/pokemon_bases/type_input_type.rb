# frozen_string_literal: true

module Types
  module PokemonBases
    class TypeInputType < Types::Bases::BaseInputObject
      argument :type_name, String, required: true, description: "Type name (e.g. fire, water, grass)"
    end
  end
end
