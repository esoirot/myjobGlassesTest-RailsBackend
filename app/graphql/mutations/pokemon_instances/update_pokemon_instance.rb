# frozen_string_literal: true

module Mutations
  module PokemonInstances
    class UpdatePokemonInstance < BaseMutation
      description "Update an existing PokémonInstance"

      argument :id,                   ID,                        required: true
      argument :clear_custom_artwork, Boolean,                   required: false, description: "Purge the attached artwork and clear image_url (bypasses .compact)"
      argument :nickname,             String,                    required: false
      argument :level,                Integer,                   required: false
      argument :exp,                  Integer,                   required: false
      argument :name,                 String,                    required: false, description: "Override or set the Pokémon name"
      argument :slug,                 String,                    required: false, description: "Override or set the slug"
      argument :poke_id,              Integer,                   required: false, description: "Override or set the Pokédex ID"
      argument :height,               Integer,                   required: false, description: "Height (decimetres)"
      argument :weight,               Integer,                   required: false, description: "Weight (hectograms)"
      argument :image_url,            String,                    required: false, description: "Default artwork URL"
      argument :stats,                [ Types::PokemonBases::StatInputType ],  required: false, description: "Base stats array"
      argument :types,                [ Types::PokemonBases::TypeInputType ],  required: false, description: "Type entries array"
      argument :type_names,           String,                    required: false, description: "Comma-separated type names (e.g. fire,flying)"

      field :pokemon_instance, Types::PokemonInstances::PokemonInstanceType, null: true

      def resolve(id:, clear_custom_artwork: false, **attrs)
        model_id = GlobalID.parse(id)&.model_id
        raise GraphQL::ExecutionError, "PokemonInstance not found" unless model_id
        instance = PokemonInstance.find(model_id)

        if clear_custom_artwork
          instance.custom_artwork.purge_later if instance.custom_artwork.attached?
          instance.update!(image_url: nil)
        end

        attrs[:stats] = attrs[:stats].map { |s| { "stat" => { "name" => s[:stat_name] }, "base_stat" => s[:base_stat] } } if attrs[:stats].present?
        attrs[:types] = attrs[:types].map { |t| { "type" => { "name" => t[:type_name] } } } if attrs[:types].present?

        attrs = attrs.compact
        instance.update!(attrs)
        { pokemon_instance: instance }
      rescue ActiveRecord::RecordNotFound
        raise GraphQL::ExecutionError, "PokemonInstance not found"
      rescue ActiveRecord::RecordInvalid => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
