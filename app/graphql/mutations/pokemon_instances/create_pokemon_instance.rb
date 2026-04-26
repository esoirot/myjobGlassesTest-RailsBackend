# frozen_string_literal: true

module Mutations
  module PokemonInstances
    class CreatePokemonInstance < BaseMutation
      description "Create a new PokémonInstance. Omit pokemonBaseId to create a custom instance."

      argument :pokemon_base_id, ID,                        required: false, description: "Relay global ID of the PokemonBase (omit for custom)"
      argument :nickname,        String,                    required: false
      argument :level,           Integer,                   required: false, default_value: 1
      argument :exp,             Integer,                   required: false, default_value: 0
      argument :name,            String,                    required: false, description: "Override or set the Pokémon name"
      argument :slug,            String,                    required: false, description: "Override or set the slug"
      argument :poke_id,         Integer,                   required: false, description: "Override the Pokédex ID for base-linked instances; auto-assigned for custom instances (client value ignored)"
      argument :height,          Integer,                   required: false, description: "Height (decimetres)"
      argument :weight,          Integer,                   required: false, description: "Weight (hectograms)"
      argument :image_url,       String,                    required: false, description: "Default artwork URL"
      argument :stats,           [ Types::PokemonBases::StatInputType ],  required: false, description: "Base stats array"
      argument :types,           [ Types::PokemonBases::TypeInputType ],  required: false, description: "Type entries array"
      argument :type_names,      String,                    required: false, description: "Comma-separated type names (e.g. fire,flying)"

      field :pokemon_instance, Types::PokemonInstances::PokemonInstanceType, null: true

      def resolve(pokemon_base_id: nil, nickname: nil, level: 1, exp: 0,
                  name: nil, slug: nil, poke_id: nil, height: nil, weight: nil,
                  image_url: nil, stats: nil, types: nil, type_names: nil)
        base = nil
        if pokemon_base_id.present?
          base = context.schema.object_from_id(pokemon_base_id, context)
          raise GraphQL::ExecutionError, "Invalid pokemonBaseId" unless base.is_a?(PokemonBase)
        end

        attrs = {
          pokemon_base: base,
          nickname:     nickname,
          level:        level,
          exp:          exp,
          name:         name,
          slug:         slug,
          poke_id:      poke_id,
          height:       height,
          weight:       weight,
          image_url:    image_url,
          type_names:   type_names
        }.compact

        attrs[:stats] = stats.map { |s| { "stat" => { "name" => s[:stat_name] }, "base_stat" => s[:base_stat] } } if stats.present?
        attrs[:types] = types.map { |t| { "type" => { "name" => t[:type_name] } } } if types.present?

        if base.nil?
          attrs[:poke_id] = PokemonInstance.where(pokemon_base_id: nil).maximum(:poke_id).to_i + 1
        end

        instance = PokemonInstance.create!(attrs)
        { pokemon_instance: instance }
      rescue ActiveRecord::RecordInvalid => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
