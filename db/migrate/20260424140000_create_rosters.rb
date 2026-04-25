# frozen_string_literal: true

class CreateRosters < ActiveRecord::Migration[8.1]
  def change
    create_table :rosters do |t|
      t.references :trainer, null: false, foreign_key: true, index: { unique: true }
      t.timestamps
    end
  end
end
