# frozen_string_literal: true

module Types
  class QueryType < Types::BaseObject
    field :node, Types::NodeType, null: true, description: "Fetches an object given its ID." do
      argument :id, ID, required: true, description: "ID of the object."
    end

    def node(id:)
      context.schema.object_from_id(id, context)
    end

    field :nodes, [ Types::NodeType, null: true ], null: true, description: "Fetches a list of objects given a list of IDs." do
      argument :ids, [ ID ], required: true, description: "IDs of the objects."
    end

    def nodes(ids:)
      ids.map { |id| context.schema.object_from_id(id, context) }
    end

    field :pokemon, Types::PokemonBaseType, null: true,
      description: "Find a Pokémon by slug" do
      argument :slug, String, required: true
    end

    def pokemon(slug:)
      PokemonBase.find_by(slug: slug)
    end

    field :pokemons, Types::PokemonBaseType.connection_type, null: false,
      description: "Paginated Pokémon list with optional search and type filter" do
      argument :search,       String, required: false, description: "Filter by name (case-insensitive)"
      argument :pokemon_type, String, required: false, description: "Filter by type (e.g. fire, water)"
    end

    def pokemons(search: nil, pokemon_type: nil)
      PokemonBase.search_by_name(search).filter_by_type(pokemon_type).order(:poke_id)
    end
  end
end
