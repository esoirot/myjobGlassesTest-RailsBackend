# frozen_string_literal: true

module Mutations
  module Trainers
    class CreateTrainer < BaseMutation
      description "Create a new Trainer (a Roster is automatically created)"

      argument :name,  String,            required: true
      argument :image, Types::UploadType, required: false, description: "Profile image (multipart upload)"

      field :trainer, Types::Trainers::TrainerType, null: true

      def resolve(name:, image: nil)
        trainer = Trainer.new(name: name)

        if image.present?
          raise GraphQL::ExecutionError, "image must be a file upload" unless image.respond_to?(:tempfile)

          trainer.image.attach(
            io:           image.tempfile,
            filename:     image.original_filename,
            content_type: image.content_type
          )
        end

        trainer.save!
        { trainer: trainer }
      rescue ActiveRecord::RecordInvalid => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
