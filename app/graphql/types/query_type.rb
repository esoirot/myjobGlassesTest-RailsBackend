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
      description: "Paginated Pokémon list with optional search, filters, and sorting" do
      argument :search,          String,                       required: false, description: "Filter by name (case-insensitive)"
      argument :pokemon_type,    String,                       required: false, description: "Filter by type (e.g. fire, water)"
      argument :poke_id_gt,      Integer,                      required: false, description: "Only Pokémon with pokeId greater than this value"
      argument :poke_id_lt,      Integer,                      required: false, description: "Only Pokémon with pokeId less than this value"
      argument :poke_id_eq,      Integer,                      required: false, description: "Exact pokeId match"
      argument :sort_by,         Types::PokemonSortFieldType,  required: false, description: "Field to sort by (default: POKE_ID ASC)"
      argument :sort_direction,  Types::SortDirectionType,     required: false, default_value: "ASC", description: "Sort direction (default: ASC)"
    end

    def pokemons(search: nil, pokemon_type: nil,
                 poke_id_gt: nil, poke_id_lt: nil, poke_id_eq: nil,
                 sort_by: nil, sort_direction: "ASC")
      PokemonBase
        .search_by_name(search)
        .filter_by_type(pokemon_type)
        .filter_poke_id_gt(poke_id_gt)
        .filter_poke_id_lt(poke_id_lt)
        .filter_poke_id_eq(poke_id_eq)
        .apply_sort(sort_by, sort_direction)
    end
  end
end
