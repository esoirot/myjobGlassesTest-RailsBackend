# frozen_string_literal: true

module Mutations
  module Trainers
    class UploadTrainerImage < BaseMutation
      description "Attach or replace the profile image for a Trainer"

      argument :id,    ID,                required: true, description: "Relay global ID of the Trainer"
      argument :image, Types::UploadType, required: true, description: "Image file (multipart upload)"

      field :trainer, Types::Trainers::TrainerType, null: true

      def resolve(id:, image:)
        trainer = context.schema.object_from_id(id, context)
        raise GraphQL::ExecutionError, "Trainer not found" unless trainer.is_a?(Trainer)
        raise GraphQL::ExecutionError, "image must be a file upload" unless image.respond_to?(:tempfile)

        trainer.image.attach(
          io:           image.tempfile,
          filename:     image.original_filename,
          content_type: image.content_type
        )
        { trainer: trainer.reload }
      end
    end
  end
end
