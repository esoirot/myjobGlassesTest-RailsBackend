# frozen_string_literal: true

module Types
  module PokemonBases
    class PokemonBaseType < Types::Bases::BaseObject
      implements Types::NodeType
      description "A Pokémon"

      field :poke_id,    Integer,                   null: false
      field :name,       String,                    null: false
      field :slug,       String,                    null: false
      field :weight,     Integer,                   null: false
      field :height,     Integer,                   null: false
      field :image_url,  String,                    null: false
      field :stats,      [ Types::PokemonBases::PokemonStatType ], null: false
      field :type_names, [ String ],                null: false
      field :permalink,  String,                    null: false

      def type_names = object.type_names.split(",")
      def permalink  = "/pokemon/#{object.slug}"
    end
  end
end
