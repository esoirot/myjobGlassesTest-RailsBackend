require "rails_helper"

RSpec.describe GraphqlPokeApi::SeedGenerator do
  let(:logger) { StringIO.new }

  let(:fetch_list_instance)    { instance_double(GraphqlPokeApi::FetchList) }
  let(:fetch_details_instance) { instance_double(GraphqlPokeApi::FetchDetails) }

  let(:list_result) do
    {
      count:   2,
      results: [
        { "name" => "bulbasaur", "artwork" => "url1" },
        { "name" => "ivysaur",   "artwork" => "url2" }
      ]
    }
  end

  let(:details_result) do
    {
      records: [
        { poke_id: 1, name: "bulbasaur", weight: 69,  image_url: "url1", stats: [], types: [] },
        { poke_id: 2, name: "ivysaur",   weight: 130, image_url: "url2", stats: [], types: [] }
      ],
      failed_names: []
    }
  end

  before do
    allow(GraphqlPokeApi::FetchList).to receive(:new).and_return(fetch_list_instance)
    allow(GraphqlPokeApi::FetchDetails).to receive(:new).and_return(fetch_details_instance)
    allow(fetch_list_instance).to receive(:call).and_return(list_result)
    allow(fetch_details_instance).to receive(:call).and_return(details_result)
    allow(File).to receive(:write)
  end

  subject(:run) { described_class.generate!(logger: logger) }

  it "passes list results to FetchDetails" do
    expect(fetch_details_instance).to receive(:call).with(list_result[:results])
    run
  end

  it "returns a RunLog with correct totals" do
    log = run
    expect(log.total_declared).to eq(2)
    expect(log.succeeded).to eq(2)
    expect(log.failed_names).to be_empty
  end

  it "writes records to db/seeds/pokemons.json" do
    expect(File).to receive(:write) do |path, content|
      expect(path.to_s).to end_with("db/seeds/pokemons.json")
      parsed = JSON.parse(content)
      expect(parsed.size).to eq(2)
    end
    run
  end

  context "when some pokemon fail" do
    let(:details_result) do
      {
        records:      [ { poke_id: 1, name: "bulbasaur", weight: 69, image_url: "url1", stats: [], types: [] } ],
        failed_names: [ "ivysaur" ]
      }
    end

    it "reflects failures in the returned RunLog" do
      log = run
      expect(log.succeeded).to eq(1)
      expect(log.failed_names).to eq([ "ivysaur" ])
    end
  end

  it "forwards list_limit and detail_batch_size to the respective classes" do
    expect(GraphqlPokeApi::FetchList).to receive(:new).with(
      hash_including(limit: 50)
    ).and_return(fetch_list_instance)

    expect(GraphqlPokeApi::FetchDetails).to receive(:new).with(
      hash_including(batch_size: 10)
    ).and_return(fetch_details_instance)

    described_class.generate!(list_limit: 50, detail_batch_size: 10, logger: logger)
  end
end
