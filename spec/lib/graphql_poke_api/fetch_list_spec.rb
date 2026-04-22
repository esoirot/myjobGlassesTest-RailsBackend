require "rails_helper"

RSpec.describe GraphqlPokeApi::FetchList do
  let(:client) { instance_double(GraphqlPokeApi::Client) }
  let(:logger) { StringIO.new }

  subject(:service) { described_class.new(client: client, limit: 2, logger: logger) }

  def api_page(results, count: 3)
    { "data" => { "pokemons" => { "count" => count, "results" => results } } }
  end

  let(:page1) do
    api_page([
      { "name" => "bulbasaur", "artwork" => "url1" },
      { "name" => "ivysaur",   "artwork" => "url2" }
    ])
  end

  let(:page2) do
    api_page([ { "name" => "venusaur", "artwork" => "url3" } ])
  end

  let(:empty_page) { api_page([]) }

  before do
    allow(client).to receive(:post).and_return(page1, page2, empty_page)
  end

  it "returns the count declared by the API" do
    result = service.call
    expect(result[:count]).to eq(3)
  end

  it "concatenates results across pages" do
    result = service.call
    expect(result[:results].map { |p| p["name"] }).to eq(%w[bulbasaur ivysaur venusaur])
  end

  it "stops after offset reaches total count" do
    # count=3, limit=2 → after page2 offset becomes 4 >= 3, stops without hitting empty_page
    service.call
    expect(client).to have_received(:post).twice
  end

  context "when a result has a nil name" do
    let(:page1) do
      api_page([
        { "name" => nil,        "artwork" => "url0" },
        { "name" => "bulbasaur", "artwork" => "url1" }
      ], count: 2)
    end

    let(:page2) { api_page([]) }

    it "skips nil-name entries" do
      result = service.call
      expect(result[:results].map { |p| p["name"] }).to eq(%w[bulbasaur])
    end

    it "logs a warning about skipped names" do
      service.call
      expect(logger.string).to include("skipped 1 nil names")
    end
  end

  it "logs page, offset, limit and running total" do
    service.call
    expect(logger.string).to include("Page 1 | offset=0 limit=2 | fetched=2/3")
    expect(logger.string).to include("Page 2 | offset=2 limit=2 | fetched=3/3")
  end
end
