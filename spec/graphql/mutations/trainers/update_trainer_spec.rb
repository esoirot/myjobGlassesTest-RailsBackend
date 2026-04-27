# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mutations::UpdateTrainer" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  let!(:trainer) { Trainer.create!(name: "Ash") }
  let(:trainer_gid) { trainer.to_gid_param }

  let(:mutation) do
    <<~GQL
      mutation UpdateTrainer($id: ID!, $name: String, $clearImage: Boolean) {
        updateTrainer(input: { id: $id, name: $name, clearImage: $clearImage }) {
          trainer { id name imageUrl }
        }
      }
    GQL
  end

  it "updates the trainer name" do
    result = execute(mutation, variables: { id: trainer_gid, name: "Misty" })
    expect(result["errors"]).to be_nil
    expect(result.dig("data", "updateTrainer", "trainer", "name")).to eq("Misty")
    expect(trainer.reload.name).to eq("Misty")
  end

  it "is a no-op when name is not provided" do
    result = execute(mutation, variables: { id: trainer_gid })
    expect(result["errors"]).to be_nil
    expect(result.dig("data", "updateTrainer", "trainer", "name")).to eq("Ash")
  end

  it "returns an error for an invalid trainer id" do
    result = execute(mutation, variables: { id: "Z2lkOi8vaW52YWxpZC8x" })
    expect(result["errors"]).not_to be_nil
  end

  it "clearImage: true is a no-op when no image is attached" do
    result = execute(mutation, variables: { id: trainer_gid, clearImage: true })
    expect(result["errors"]).to be_nil
    expect(result.dig("data", "updateTrainer", "trainer", "imageUrl")).to be_nil
  end

  it "clearImage: true purges the image when one is attached" do
    tempfile = Tempfile.new([ "trainer", ".png" ])
    tempfile.write("\x89PNG\r\n")
    tempfile.rewind
    trainer.image.attach(io: tempfile, filename: "trainer.png", content_type: "image/png")
    expect(trainer.image.attached?).to be true

    result = execute(mutation, variables: { id: trainer_gid, clearImage: true })
    expect(result["errors"]).to be_nil
    expect(trainer.reload.image.attached?).to be false
  end
end
