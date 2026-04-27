# frozen_string_literal: true

module Types
  class QueryType < Types::Bases::BaseObject
    # -------------------------------------------------------
    # Node interface
    # -------------------------------------------------------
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

    # -------------------------------------------------------
    # Pokemon Bases
    # -------------------------------------------------------
    field :pokemon, Types::PokemonBases::PokemonBaseType, null: true,
      description: "Find a Pokémon by slug" do
      argument :slug, String, required: true
    end

    def pokemon(slug:)
      PokemonBase.find_by(slug: slug)
    end

    field :pokemons, Types::PokemonBases::PokemonBaseType.connection_type, null: false,
      description: "Paginated Pokémon list with optional search, filters, and sorting" do
      argument :search,          String,                       required: false, description: "Filter by name (case-insensitive)"
      argument :pokemon_type,    String,                       required: false, description: "Filter by type (e.g. fire, water)"
      argument :poke_id_gt,      Integer,                      required: false, description: "Only Pokémon with pokeId greater than this value"
      argument :poke_id_lt,      Integer,                      required: false, description: "Only Pokémon with pokeId less than this value"
      argument :sort_by,         Types::PokemonBases::PokemonSortFieldType,  required: false, description: "Field to sort by (default: POKE_ID ASC)"
      argument :sort_direction,  Types::SortDirectionType,     required: false, default_value: "ASC", description: "Sort direction (default: ASC)"
    end

    def pokemons(search: nil, pokemon_type: nil,
                 poke_id_gt: nil, poke_id_lt: nil,
                 sort_by: nil, sort_direction: "ASC")
      PokemonBase
        .search_by_name(search)
        .filter_by_type(pokemon_type)
        .filter_poke_id_gt(poke_id_gt)
        .filter_poke_id_lt(poke_id_lt)
        .apply_sort(sort_by, sort_direction)
    end

    # -------------------------------------------------------
    # Pokemon Instances
    # -------------------------------------------------------
    field :pokemon_instance, Types::PokemonInstances::PokemonInstanceType, null: true,
      description: "Fetch a single PokémonInstance by Relay global ID" do
      argument :id, ID, required: true
    end

    def pokemon_instance(id:)
      obj = context.schema.object_from_id(id, context)
      obj.is_a?(PokemonInstance) ? obj : nil
    end

    field :pokemon_instances, Types::PokemonInstances::PokemonInstanceType.connection_type, null: false,
      description: "Paginated PokémonInstance list with optional search, filters, and sorting" do
      argument :search,         String,                              required: false, description: "Filter by base Pokémon name"
      argument :nickname,       String,                              required: false, description: "Filter by nickname (partial match)"
      argument :pokemon_type,   String,                              required: false, description: "Filter by type (e.g. fire, water)"
      argument :poke_id_gt,     Integer,                             required: false
      argument :poke_id_lt,     Integer,                             required: false
      argument :level_gt,           Integer,                             required: false
      argument :level_lt,           Integer,                             required: false
      argument :not_in_any_roster,  Boolean,                             required: false, description: "When true, return only instances not assigned to any roster"
      argument :sort_by,            Types::PokemonInstances::PokemonInstanceSortFieldType, required: false
      argument :sort_direction,     Types::SortDirectionType,            required: false, default_value: "ASC"
    end

    def pokemon_instances(search: nil, nickname: nil, pokemon_type: nil,
                          poke_id_gt: nil, poke_id_lt: nil,
                          level_gt: nil, level_lt: nil,
                          not_in_any_roster: nil,
                          sort_by: nil, sort_direction: "ASC")
      PokemonInstance
        .search_name_or_nickname(search)
        .filter_by_type(pokemon_type)
        .filter_poke_id_gt(poke_id_gt)
        .filter_poke_id_lt(poke_id_lt)
        .search_by_nickname(nickname)
        .filter_level_gt(level_gt)
        .filter_level_lt(level_lt)
        .not_in_any_roster(not_in_any_roster)
        .apply_sort(sort_by, sort_direction)
        .preload(:pokemon_base, custom_artwork_attachment: :blob)
    end

    # -------------------------------------------------------
    # Trainers
    # -------------------------------------------------------
    field :trainer, Types::Trainers::TrainerType, null: true,
      description: "Fetch a single Trainer by Relay global ID" do
      argument :id, ID, required: true
    end

    def trainer(id:)
      obj = context.schema.object_from_id(id, context)
      obj.is_a?(Trainer) ? obj : nil
    end

    field :trainers, Types::Trainers::TrainerType.connection_type, null: false,
      description: "Paginated Trainer list with optional search and sorting" do
      argument :search,         String,                      required: false, description: "Filter by name (partial match)"
      argument :sort_by,        Types::Trainers::TrainerSortFieldType, required: false, description: "Field to sort by (default: ID ASC)"
      argument :sort_direction, Types::SortDirectionType,    required: false, default_value: "ASC"
    end

    def trainers(search: nil, sort_by: nil, sort_direction: "ASC")
      Trainer
        .search_by_name(search)
        .apply_sort(sort_by, sort_direction)
        .preload(image_attachment: :blob, roster: { pokemon_instances: [ :pokemon_base, custom_artwork_attachment: :blob ] })
    end

    field :top_trainers, [ Types::Trainers::TrainerType ], null: false,
      description: "Trainers ranked by total roster stats (highest first)" do
      argument :limit, Integer, required: false, description: "Maximum number of trainers to return"
    end

    def top_trainers(limit: nil)
      trainers = Trainer
        .includes(image_attachment: :blob, roster: { pokemon_instances: [ :pokemon_base, custom_artwork_attachment: :blob ] })
        .sort_by { |t| -t.total_roster_stats }
      limit ? trainers.first(limit) : trainers
    end
  end
end
