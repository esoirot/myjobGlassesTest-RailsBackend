# frozen_string_literal: true

module Mutations
  module Trainers
    class DeleteTrainer < BaseMutation
      description "Delete a Trainer and their Roster"

      argument :id, ID, required: true, description: "Relay global ID of the Trainer"

      field :success, Boolean, null: false

      def resolve(id:)
        trainer = context.schema.object_from_id(id, context)
        raise GraphQL::ExecutionError, "Trainer not found" unless trainer.is_a?(Trainer)

        trainer.destroy!
        { success: true }
      end
    end
  end
end
