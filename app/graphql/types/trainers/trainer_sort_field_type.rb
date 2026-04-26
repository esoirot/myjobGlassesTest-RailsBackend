# frozen_string_literal: true

module Types
  module Trainers
    class TrainerSortFieldType < Types::Bases::BaseEnum
      description "Fields available for sorting the Trainer list"

      value "ID",   value: "id",   description: "Sort by database ID"
      value "NAME", value: "name", description: "Sort alphabetically by name"
    end
  end
end
