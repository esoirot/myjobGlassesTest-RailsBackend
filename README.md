# README
## MyJobGlasses Test

This project is a Rails API-only application that imports Pokémon data from a public GraphQL API and exposes it through its own GraphQL endpoint.

It includes:

External GraphQL data ingestion (PokeAPI)
Background job processing (Rails ActiveJob)
GraphQL API (graphql-ruby)
SQLite database
Test suite (RSpec)
API documentation (Swagger / rswag)

## Tech Stack
Ruby: 4.0.2
Rails: 8.1.3
Database: SQLite3
API: GraphQL (graphql-ruby)
Testing: RSpec
Documentation: Swagger (rswag)
Jobs: Rails ActiveJob (async adapter)

## Setup Instructions
1. Clone the repository
git clone <repo-url>
cd pokemon_importer

2. Install dependencies
bundle install

3. Setup database
rails db:create
rails db:migrate

4. Seed / Import Pokémon data
This will fetch Pokémon from the external GraphQL API and enqueue background jobs to store them.

rails db:seed

5. Run the server
rails server

API will be available at:
http://localhost:3000

## API Overview
### GraphQL Endpoint
POST /graphql

Example query:
query {
  pokemons {
    name
    poke_id
    weight
    image_url
  }
}

You can also use GraphiQL in development.

### Architecture
Data flow:
PokeAPI GraphQL
        ↓
Rails Importer (Faraday)
        ↓
ActiveJob (async worker)
        ↓
SQLite Database
        ↓
GraphQL API (graphql-ruby)
        ↓
Client consumption

### Background Jobs
This project uses Rails built-in ActiveJob with async adapter.

No external job server is required.

Jobs:
PokemonDetailJob → fetches full Pokémon details and stores them in DB

### Testing
RSpec is used for testing.

Run tests with:
bundle exec rspec

### API Documentation (Swagger)
Swagger UI is available via rswag:

http://localhost:3000/api-docs

It documents available API endpoints.

## Key Features
Import Pokémon from external GraphQL API
Store structured Pokémon data in SQLite
Async processing with Rails jobs
GraphQL API for querying data
Swagger documentation for endpoints
Test coverage with RSpec

## System Requirements
Ruby 4.0.2
Rails 8.1.3
Bundler installed
SQLite3

## Notes
This project uses API-only Rails mode
No frontend is included
Background jobs use async adapter (no Sidekiq required)
Designed for simplicity and demonstration purposes