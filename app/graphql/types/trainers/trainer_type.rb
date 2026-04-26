# frozen_string_literal: true

module Types
  module Trainers
    class TrainerType < Types::Bases::BaseObject
      include Rails.application.routes.url_helpers

      implements Types::NodeType
      description "A Pokémon Trainer with a team Roster"

      field :name,               String,            null: false
      field :image_url,          String,            null: true
      field :roster,             Types::Rosters::RosterType, null: false
      field :total_roster_stats, Integer,           null: false, description: "Sum of all roster members' computed stats"

      def image_url
        return nil unless object.image.attached?

        rails_blob_url(object.image, only_path: false)
      end

      def total_roster_stats = object.total_roster_stats
    end
  end
end
