# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Tests
bundle exec rspec                                      # full suite
bundle exec rspec spec/lib/graphql_poke_api/           # seed pipeline specs only
bundle exec rspec spec/path/to/file_spec.rb            # single file
bundle exec rspec spec/path/to/file_spec.rb:42         # single example by line

# Linting
bundle exec rubocop                                    # check (rubocop-rails-omakase style)
bundle exec rubocop -a                                 # auto-fix safe offenses

# Database
rails db:create db:migrate                             # initial setup
rails db:seed                                          # load db/seeds/pokemons.json into DB

# Seed generation (fetch from external API, writes db/seeds/pokemons.json)
rails runner 'GraphqlPokeApi::SeedGenerator.generate!'
rails runner 'GraphqlPokeApi::SeedGenerator.generate!(list_limit: 50, detail_batch_size: 25)'

# Server
rails server                                           # http://localhost:3000
```

## Architecture

Rails 8.1 API-only app. Primary endpoint: `POST /graphql` (GraphQL). REST endpoint: `GET /api/v1/trainers/top_stats` (CSV export). Swagger UI at `/api-docs`.

### Two separate concerns

**1. Seed pipeline** (`lib/graphql_poke_api/`) — fetches Pokémon from the external [GraphQL PokeAPI](https://graphql-pokeapi.graphcdn.app/) and writes `db/seeds/pokemons.json`. Then `rails db:seed` reads that file and inserts records into the DB via individual `PokemonBase.create!` calls in a transaction. These are two distinct steps.

Pipeline classes and their responsibilities:
- `Client` — Net::HTTP wrapper. Raises `GraphqlPokeApi::RetriableError` (a custom `StandardError` subclass) for HTTP 429/5xx non-JSON responses so callers can distinguish transient failures from permanent ones.
- `FetchList` — sequential pagination of the `/pokemons` query (100/page default). Returns `{ count:, results: [] }` where `count` is the total declared by the API.
- `FetchDetails` — takes the list and fires `batch_size` (default 50) concurrent HTTP requests at once using `Parallel.map(batch, in_threads:)`. Retries up to 3 times with exponential backoff (2s → 4s → 8s) on `RetriableError`. Returns `{ records:, failed_names: }`.
- `RunLog` — value object that holds totals and prints the summary.
- `SeedGenerator` — orchestrator. Entry point: `GraphqlPokeApi::SeedGenerator.generate!`.

**2. GraphQL API** (`app/graphql/`) — graphql-ruby with Relay-style node identification and `GraphQL::Dataloader` enabled. Schema is `MyJobGlassesTestRailsBackendSchema`.

Query entry points on `QueryType`:
- `pokemon(slug: String!)` — fetch a single Pokémon by slug; returns null if not found
- `pokemons(first:, after:, last:, before:, search:, pokemonType:, pokeIdGt:, pokeIdLt:, sortBy:, sortDirection:)` — Relay cursor-paginated list with optional name search, type filter, poke_id range filters, and sorting
- `pokemonInstance(id: ID!)` — fetch a single PokemonInstance by Relay global ID; returns null if not found
- `pokemonInstances(first:, after:, last:, before:, search:, nickname:, pokemonType:, pokeIdGt:, pokeIdLt:, levelGt:, levelLt:, sortBy:, sortDirection:)` — Relay cursor-paginated list; `search` does an OR match on base Pokémon name and instance nickname (`search_name_or_nickname` scope); `nickname` filters by instance nickname only (partial match); resolver appends `.preload(:pokemon_base, custom_artwork_attachment: :blob)` to batch-load associations for the page
- `trainer(id: ID!)` — fetch a single Trainer by Relay global ID; returns null if not found
- `trainers(first:, after:, last:, before:, search:, sortBy:, sortDirection:)` — Relay cursor-paginated list; `search` filters by trainer name (partial match); `sortBy` accepts `TrainerSortFieldType` (`ID`, `NAME`); resolver appends `.preload(image_attachment: :blob, roster: { pokemon_instances: [:pokemon_base, custom_artwork_attachment: :blob] })` to batch-load the full association chain for the page
- `topTrainers(limit: Int)` — returns `[TrainerType!]!` sorted by `totalRosterStats` DESC (highest first); `limit` is optional; sorting is done in Ruby after eager loading (`includes image_attachment: :blob, roster -> pokemon_instances -> [:pokemon_base, custom_artwork_attachment: :blob]`)

Mutations on `MutationType`:
- `createPokemonInstance(pokemonBaseId:, nickname:, level:, exp:, name:, slug:, pokeId:, height:, weight:, imageUrl:, stats:, types:, typeNames:)` — creates a new instance; `pokemonBaseId` is optional — omit to create a custom instance (no PokemonBase link); all own-field arguments are optional and store values directly on the instance row. **`pokeId` auto-assignment for custom instances**: any client-provided `pokeId` is overwritten with `PokemonInstance.where(pokemon_base_id: nil).maximum(:poke_id).to_i + 1` (first custom instance gets 1; sequence is isolated from base-linked instance poke_ids). Base-linked instances store the client-provided value unchanged.
- `updatePokemonInstance(id:, nickname:, level:, exp:, name:, slug:, pokeId:, height:, weight:, imageUrl:, stats:, types:, typeNames:, clearCustomArtwork:)` — partial update; only provided fields change; own fields take priority over PokemonBase values in resolvers. `clearCustomArtwork: true` runs a two-step clear: `purge_later` on the Active Storage attachment (if any) then `update!(image_url: nil)` — this bypasses `.compact` so `image_url` is explicitly set to nil, causing `artworkUrl` to fall back to the base or `default.jpg`. The `id` is resolved via `GlobalID.parse(id)&.model_id` + `PokemonInstance.find` (raises `GraphQL::ExecutionError` for nil or not-found IDs).
- `deletePokemonInstance(id:)` — returns `{ success: Boolean }`
- `uploadPokemonInstanceArtwork(id:, image: Upload)` — attaches a custom image via Apollo Upload multipart spec
- `createTrainer(name:, image:)` — creates a Trainer; `image` is an optional Upload; a Roster is auto-created in the same transaction via `after_create :create_roster!`; returns `{ trainer: TrainerType }`
- `updateTrainer(id:, name:)` — partial update; only `name` if provided; returns `{ trainer: TrainerType }`
- `deleteTrainer(id:)` — cascade-destroys the Roster; roster members have `roster_id` set to `NULL` (not deleted); returns `{ success: Boolean }`
- `uploadTrainerImage(id:, image: Upload!)` — attaches or replaces profile image; same duck-typing check (`respond_to?(:tempfile)`) as artwork upload; returns `{ trainer: TrainerType }`
- `addPokemonToRoster(rosterId:, pokemonInstanceId:)` — adds a PokemonInstance to a Roster; raises if roster already has 6 members or if the instance already belongs to another Roster; returns `{ roster: RosterType }`
- `removePokemonFromRoster(rosterId:, pokemonInstanceId:)` — sets `roster_id` to `nil` on the instance; raises if the instance is not a member of that Roster; returns `{ roster: RosterType }`

Input types for mutations:
- `StatInputType` — `statName: String!`, `baseStat: Int!`; mapped to `{ "stat" => { "name" => statName }, "base_stat" => baseStat }` before storage
- `TypeInputType` — `typeName: String!`; mapped to `{ "type" => { "name" => typeName } }` before storage

Types:
- `PokemonBaseType` — implements `NodeType`; fields: `pokeId`, `name`, `slug`, `weight`, `height`, `imageUrl`, `stats`, `typeNames`, `permalink` (virtual: `"/pokemon/#{slug}"`)
- `PokemonInstanceType` — implements `NodeType`; each base-derived field (`pokeId`, `name`, `slug`, `weight`, `height`, `permalink`, `typeNames`) resolves from the instance's own column first, then falls back to the linked PokemonBase; `typeNames` returns `[]` when neither own nor base data is available; `stats` returns computed level-scaled values using `effective_stats` (own stats > base stats > `[]`); own fields: `isCustom` (Boolean), `nickname` (computed — see below), `level`, `exp`, `artworkUrl`, `totalStats: Int!` (sum of all `base_stat` values from `computed_stats`)
- `TrainerType` — implements `NodeType`; fields: `name: String!`, `imageUrl: String` (null when no image attached; resolved via `rails_blob_url` from included `url_helpers`), `roster: RosterType!`, `totalRosterStats: Int!` (sum of all roster members' `total_stats`; delegated to `Trainer#total_roster_stats`)
- `RosterType` — implements `NodeType`; fields: `trainer: TrainerType!`, `pokemonInstances: [PokemonInstanceType!]!` (plain list, no pagination — bounded to 6), `memberCount: Int!` (uses `.size` so it reads from the in-memory association when preloaded, avoiding a COUNT query)
- `PokemonStatType` — `name` (from `stat.name` nested key), `baseStat`
- `PokemonSortFieldType` (enum) — `POKE_ID`, `NAME`, `WEIGHT`, `HEIGHT`, `STAT_HP`, `STAT_ATTACK`, `STAT_DEFENSE`, `STAT_SPECIAL_ATTACK`, `STAT_SPECIAL_DEFENSE`, `STAT_SPEED`
- `PokemonInstanceSortFieldType` (enum) — all of the above plus `LEVEL`, `NICKNAME`, `EXP`
- `TrainerSortFieldType` (enum) — `ID`, `NAME`
- `SortDirectionType` (enum) — `ASC`, `DESC`
- `UploadType` (scalar) — Apollo Upload passthrough; `coerce_input` returns value unchanged; cannot be returned

**Nickname display logic** (computed in `PokemonInstanceType#nickname`, never stored):

| Stored `nickname` | Custom artwork? | Has PokemonBase? | Displayed as |
|---|---|---|---|
| present | any | any | stored nickname |
| nil/blank | attached | any | `"custom pokémon"` |
| nil/blank | not attached | yes | `PokemonBase.name` |
| nil/blank | not attached | no (custom) | `"custom pokémon"` |

**`artworkUrl` fallback chain** (in `PokemonInstanceType#artwork_url`):
1. Custom artwork attached → Active Storage blob URL (`rails_blob_url`)
2. Instance's own `image_url` column is present → use it directly
3. Has PokemonBase → `pokemon_base.image_url`
4. No base, no artwork, no own image_url → `http://host[:port]/images/default.jpg` (built from `Rails.application.routes.default_url_options`; served as a static Rails file from `public/images/`)

**Stat growth formula** (applied in `PokemonInstance#computed_stats` via `effective_stats`; runs for any instance with stats — custom or not):
```
stat = base_stat + floor( (level - 1) × (base_stat / 50.0 + total_base_stats / 100.0) )
```
Where `total_base_stats` = sum of all `base_stat` values on the linked PokemonBase ("combined individual value"). At level 1, growth = 0 so `computed_stats` equals the raw base stats exactly. Stats never drop below PokemonBase values.

This formula intentionally omits **Individual Values (IVs)** (per-stat hidden values 0–31) and **Effort Values (EVs)** (training boosts) from the real Pokémon stat formula. Both are documented as future extension points in `documentation/planified_things/pokemon_instance_stats.md`.

**`PokemonInstance#total_stats`** — sum of all `base_stat` values from `computed_stats` (level-scaled). Returns 0 for instances with no stats.

**`Trainer#total_roster_stats`** — sums `total_stats` across all roster members. Returns 0 for trainers with an empty roster. Used by `topTrainers` query and the CSV export.

### REST API

**`GET /api/v1/trainers/top_stats`** (`Api::V1::TrainersController#top_stats`) — CSV export of trainers ranked by total roster stats.
- Query param: `limit` (optional integer) — caps the number of trainers returned (same ranking logic as `topTrainers`)
- Response: `Content-Type: text/csv`, `Content-Disposition: attachment; filename="best-trainers.csv"`
- Columns: `Trainer`, `Trainer Total Stats`, `Pokémon Name`, `Nickname`, `Level`, `Pokémon Stats Sum`
- One row per roster member per trainer; trainers ordered by `total_roster_stats` DESC; trainers with empty rosters emit a single row with nil Pokémon columns
- Nickname follows the same display logic as `PokemonInstanceType#nickname` (stored nickname → "custom pokémon" if artwork attached → base name → "custom pokémon")
- Eager loads `image_attachment: :blob, roster -> pokemon_instances -> [:pokemon_base, custom_artwork_attachment: :blob]` to avoid N+1 queries; blob must be included (not just the attachment) so `rails_blob_url` can generate URLs without extra queries
- `limit` parameter accepted by Swagger but **not applied** in the controller — all trainers are always returned (removed in commit `458aba8`)
- Spec: `spec/integration/trainers_spec.rb` (rswag)

### N+1 query prevention

Two complementary strategies are used — keep both in sync when adding new resolvers or associations:

**1. SQL-level (filtering & sorting)** — `PokemonInstance` scopes (`search_name_or_nickname`, `filter_by_type`, `filter_poke_id_gt`, `filter_poke_id_lt`) and `apply_sort` use `LEFT JOIN pokemon_bases` + `COALESCE` so fallback logic runs in a single query with no per-row association loads.

**2. Resolver-level preloading (list queries)** — list resolvers in `QueryType` append `preload`/`includes` so all associations needed by field resolvers are batch-loaded once for the page:

| Resolver | Preloaded associations |
|---|---|
| `pokemon_instances` | `:pokemon_base`, `custom_artwork_attachment: :blob` |
| `trainers` | `image_attachment: :blob`, `roster: { pokemon_instances: [:pokemon_base, custom_artwork_attachment: :blob] }` |
| `top_trainers` | same as `trainers` (via `includes`) |
| REST `top_stats` | same as `top_trainers` (via `includes`) |

`preload` is used instead of `includes` on `pokemon_instances` and `trainers` to avoid conflicts with the `LEFT JOIN`s already added by active filter scopes. `preload` always issues separate IN-query batches regardless of existing joins.

`GraphQL::Dataloader` is enabled on the schema but no custom `DataLoader::Source` classes exist — batch loading is handled entirely by resolver-level preloads instead.

N+1 regression tests live in `spec/graphql/query_type_spec.rb` under `"N+1 query prevention"`, using the `QueryCounter` helper from `spec/support/query_counter.rb`. Each test asserts a fixed query-count ceiling for a multi-record scenario.

### lib autoloading

`config/application.rb` sets `config.autoload_lib(ignore: %w[assets tasks])`, so all classes under `lib/graphql_poke_api/` are available in Rails without explicit requires. The `require_relative` calls inside `seed_generator.rb` are there so the file can also be loaded standalone (e.g. via `rails runner`).

### Legacy code

`lib/graphql_poke_api_deprecated/` and `lib/graphql_poke_api_old/` are kept for reference but are not loaded or used. Specs under `spec/lib/graphql_poke_api_old/` cover the old version only.

### Database

SQLite3. The three schema files (`db/queue_schema.rb`, `db/cache_schema.rb`, `db/cable_schema.rb`) define solid_queue, solid_cache, and solid_cable tables respectively.

App tables:
- `pokemon_bases` (migrations `20260422185428`, `20260423130653`). Model: `PokemonBase`. Uses `serialize :stats, coder: JSON` and `serialize :types, coder: JSON` — note that `attribute :stats, :json` does **not** auto-parse SQLite text columns in this environment; `serialize` is required. The `type_names` column (comma-separated, e.g. `"grass,poison"`) is denormalized from `types` at seed time for simple LIKE-based type filtering.
- `pokemon_instances` (migrations `20260423164327`, `20260424100000`, `20260424120000`, `20260424150000`). Model: `PokemonInstance`. `belongs_to :pokemon_base, optional: true` (nullable — `nil` means custom instance), `belongs_to :roster, optional: true` (nullable — `nil` means not on any roster), `has_one_attached :custom_artwork`. Uses `serialize :stats, coder: JSON` and `serialize :types, coder: JSON`. Columns: `pokemon_base_id` (integer, nullable FK), `roster_id` (integer, nullable FK), `nickname` (string, nullable), `level` (integer, default 1), `exp` (integer, default 0), `poke_id` (integer, nullable), `name` (string, nullable), `slug` (string, nullable), `height` (integer, nullable), `weight` (integer, nullable), `image_url` (string, nullable), `stats` (text/JSON, nullable), `types` (text/JSON, nullable), `type_names` (string, default `""`).
- `trainers` (migration `20260424130000`). Model: `Trainer`. `has_one :roster, dependent: :destroy`, `has_one_attached :image`. `validates :name, presence: true`. `after_create :create_roster!` auto-creates a Roster in the same transaction. `scope :search_by_name` (LIKE). `self.apply_sort(field, direction)` supports `id` and `name`.
- `rosters` (migration `20260424140000`). Model: `Roster`. `belongs_to :trainer`, `has_many :pokemon_instances, dependent: :nullify` (sets `roster_id = NULL` on members when roster is destroyed — does **not** delete instances). `MAX_MEMBERS = 6`. Domain methods: `add_pokemon(instance)` — validates count < 6 via `pokemon_instances.count`, raises `ActiveRecord::RecordInvalid` if full, calls `instance.update!(roster: self)`; `remove_pokemon(instance)` — returns `false` if `instance.roster_id != id`, else calls `instance.update!(roster: nil)` and returns `true`. Unique index on `trainer_id` ensures one roster per trainer at the DB level.
- Active Storage tables (`active_storage_blobs`, `active_storage_attachments`, `active_storage_variant_records`) — migration `20260423164326`.

`PokemonBase` model scopes: `search_by_name`, `filter_by_type`, `filter_poke_id_gt`, `filter_poke_id_lt`. Class method `apply_sort(field, direction)` — column sorts use `quote_column_name`; stat sorts use a SQLite `json_each()` correlated subquery against the `stats` JSON array. Both the stat name and direction are whitelisted via `SORTABLE_COLUMNS` and `SORTABLE_STATS` constants before reaching SQL.

`PokemonInstance` model scopes: `search_by_nickname`, `filter_level_gt`, `filter_level_lt` (own-field only). Instance-aware scopes that check the instance's own column first then fall back to `pokemon_bases` via `COALESCE` + `LEFT JOIN`: `search_by_base_name`, `search_name_or_nickname` (OR match on base name + instance nickname — used by `QueryType#pokemon_instances` for the `search` argument), `filter_by_type`, `filter_poke_id_gt`, `filter_poke_id_lt`. Class method `apply_sort(field, direction)` — own columns (`level`, `nickname`, `exp`) sort on `pokemon_instances.*`; base columns (`poke_id`, `name`, `weight`, `height`) and stats use `LEFT JOIN` + `COALESCE(pokemon_instances.col, pokemon_bases.col)` so own values take priority when set. `QueryType#pokemon_instances` no longer adds an explicit join — each scope and `apply_sort` add `LEFT JOIN` as needed. Instance methods: `custom?` (returns `true` when `pokemon_base_id.nil?`); `effective_stats` (returns own `stats` if set, else `pokemon_base.stats`, else `[]`); `computed_stats` (applies the stat growth formula to `effective_stats`; returns `[]` only when `effective_stats` is blank).

`Trainer` model: `scope :search_by_name` (LIKE), `self.apply_sort(field, direction)` (supports `id`, `name`; falls back to `id ASC` for unknown fields). `SORTABLE_COLUMNS = %w[id name]`.

`Roster` model: domain methods `add_pokemon` and `remove_pokemon` encapsulate all membership mutations — mutations call these methods rather than manipulating the association directly.

**Image upload**: Uses `apollo_upload_server` gem (Rack middleware). Middleware parses multipart requests (Apollo Upload spec) before GraphQL execution and replaces `null` variable placeholders with an upload object. Files stored with Active Storage on local disk (`:local` service in dev, `:test` service in test). `artworkUrl` is resolved via `rails_blob_url` from `Rails.application.routes.url_helpers` included in `PokemonInstanceType`. Host is set globally by `config/initializers/routes_url_options.rb` which copies `config.action_controller.default_url_options` into `Rails.application.routes.default_url_options`.

**Upload file type validation**: `apollo_upload_server` v2.1.8 wraps uploaded files in `Wrappers::UploadedFile`, which is a `DelegateClass` of `ActionDispatch::Http::UploadedFile` — not a subclass. `is_a?(ActionDispatch::Http::UploadedFile)` returns `false` for this wrapper, causing a false rejection. `UploadPokemonInstanceArtwork#resolve` uses `respond_to?(:tempfile)` (duck typing) instead, which returns `true` for both `ActionDispatch::Http::UploadedFile` and the gem wrapper.

**Seeding caveat**: Rails 8.1's `insert_all` applies `type.serialize(type.cast(value))` to every attribute, which double-encodes a pre-serialized JSON string through the `serialize` coder (stores a JSON string of a JSON string). Reading it back yields a String instead of an Array. `db/seeds.rb` avoids this by passing raw Ruby Arrays to `PokemonBase.create!`, which calls `type.serialize(Array)` → `JSON.dump(Array)` correctly.
