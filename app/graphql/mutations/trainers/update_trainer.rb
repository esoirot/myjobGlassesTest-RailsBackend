# frozen_string_literal: true

module Mutations
  module Trainers
    class UpdateTrainer < BaseMutation
      description "Update an existing Trainer"

      argument :id,          ID,      required: true
      argument :name,        String,  required: false
      argument :clear_image, Boolean, required: false, description: "Purge the attached profile image"

      field :trainer, Types::Trainers::TrainerType, null: true

      def resolve(id:, name: nil, clear_image: false)
        # trainer = context.schema.object_from_id(id, context)
        model_id = GlobalID.parse(id)&.model_id
        raise GraphQL::ExecutionError, "PokemonInstance not found" unless model_id
        trainer = Trainer.find(model_id)
        raise GraphQL::ExecutionError, "Trainer not found" unless trainer.is_a?(Trainer)

        if clear_image
          trainer.image.purge_later if trainer.image.attached?
        end

        trainer.update!(name: name) if name.present?
        { trainer: trainer }
      rescue ActiveRecord::RecordInvalid => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
