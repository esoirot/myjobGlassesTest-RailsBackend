# frozen_string_literal: true

module Mutations
  module PokemonInstances
    class DeletePokemonInstance < BaseMutation
      description "Delete a PokémonInstance"

      argument :id, ID, required: true, description: "Relay global ID of the PokemonInstance"

      field :success, Boolean, null: false

      def resolve(id:)
        instance = context.schema.object_from_id(id, context)
        raise GraphQL::ExecutionError, "PokemonInstance not found" unless instance.is_a?(PokemonInstance)

        instance.destroy!
        { success: true }
      end
    end
  end
end
