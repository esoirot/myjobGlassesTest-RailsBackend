# frozen_string_literal: true

class CreateTrainers < ActiveRecord::Migration[8.1]
  def change
    create_table :trainers do |t|
      t.string :name, null: false
      t.timestamps
    end

    add_index :trainers, :name
  end
end
