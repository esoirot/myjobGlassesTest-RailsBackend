# frozen_string_literal: true

module Mutations
  module PokemonInstances
    class UploadPokemonInstanceArtwork < BaseMutation
      description "Attach a custom artwork image to a PokémonInstance"

      argument :id,    ID,                required: true, description: "Relay global ID of the PokemonInstance"
      argument :image, Types::UploadType, required: true, description: "Image file (multipart upload)"

      field :pokemon_instance, Types::PokemonInstances::PokemonInstanceType, null: true

      def resolve(id:, image:)
        instance = context.schema.object_from_id(id, context)
        raise GraphQL::ExecutionError, "PokemonInstance not found" unless instance.is_a?(PokemonInstance)
        raise GraphQL::ExecutionError, "image must be a file upload" unless image.respond_to?(:tempfile)

        instance.custom_artwork.attach(
          io:           image.tempfile,
          filename:     image.original_filename,
          content_type: image.content_type
        )
        { pokemon_instance: instance.reload }
      end
    end
  end
end
