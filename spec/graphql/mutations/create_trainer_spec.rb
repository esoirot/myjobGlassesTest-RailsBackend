# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mutations::CreateTrainer" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  let(:mutation) do
    <<~GQL
      mutation CreateTrainer($name: String!) {
        createTrainer(input: { name: $name }) {
          trainer { id name imageUrl roster { id memberCount } }
        }
      }
    GQL
  end

  it "creates a Trainer and auto-creates a Roster" do
    result = execute(mutation, variables: { name: "Ash" })
    data = result.dig("data", "createTrainer", "trainer")
    expect(result["errors"]).to be_nil
    expect(data["name"]).to eq("Ash")
    expect(data["imageUrl"]).to be_nil
    expect(data["roster"]).not_to be_nil
    expect(data["roster"]["memberCount"]).to eq(0)
    expect(Trainer.count).to eq(1)
    expect(Roster.count).to eq(1)
  end

  it "returns an error when name is blank" do
    result = execute(mutation, variables: { name: "" })
    expect(result["errors"]).not_to be_nil
  end
end
