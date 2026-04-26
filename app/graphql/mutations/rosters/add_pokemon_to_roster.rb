# frozen_string_literal: true

module Mutations
  module Rosters
    class AddPokemonToRoster < BaseMutation
      description "Add a PokémonInstance to a Roster (max 6 members)"

      argument :roster_id,           ID, required: true, description: "Relay global ID of the Roster"
      argument :pokemon_instance_id, ID, required: true, description: "Relay global ID of the PokemonInstance"

      field :roster, Types::Rosters::RosterType, null: true

      def resolve(roster_id:, pokemon_instance_id:)
        roster = context.schema.object_from_id(roster_id, context)
        raise GraphQL::ExecutionError, "Roster not found" unless roster.is_a?(Roster)

        instance = context.schema.object_from_id(pokemon_instance_id, context)
        raise GraphQL::ExecutionError, "PokemonInstance not found" unless instance.is_a?(PokemonInstance)

        raise GraphQL::ExecutionError, "PokemonInstance already belongs to a Roster" if instance.roster_id.present?

        roster.add_pokemon(instance)
        { roster: roster.reload }
      rescue ActiveRecord::RecordInvalid => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
