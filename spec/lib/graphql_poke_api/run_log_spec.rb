require "rails_helper"

RSpec.describe GraphqlPokeApi::RunLog do
  subject(:log) do
    described_class.new(
      total_declared: 100,
      succeeded:      97,
      failed_names:   %w[missingno deoxys-attack wormadam-plant]
    )
  end

  it "exposes total_declared, succeeded, and failed_names" do
    expect(log.total_declared).to eq(100)
    expect(log.succeeded).to eq(97)
    expect(log.failed_names).to eq(%w[missingno deoxys-attack wormadam-plant])
  end

  describe "#print_summary" do
    let(:output) { StringIO.new }

    before { log.print_summary(logger: output) }

    it "prints total declared by API" do
      expect(output.string).to include("Total declared by API : 100")
    end

    it "prints succeeded count" do
      expect(output.string).to include("Successfully fetched  : 97")
    end

    it "prints failed count" do
      expect(output.string).to include("Failed                : 3")
    end

    it "prints failed names when present" do
      expect(output.string).to include("Failed names")
      expect(output.string).to include("missingno")
    end
  end

  describe "#print_summary with no failures" do
    subject(:log) do
      described_class.new(total_declared: 10, succeeded: 10, failed_names: [])
    end

    it "does not print the failed names line" do
      output = StringIO.new
      log.print_summary(logger: output)
      expect(output.string).not_to include("Failed names")
    end
  end
end
