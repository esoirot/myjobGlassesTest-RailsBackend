# React Frontend — GraphQL Consumption Spec

## Endpoint

| Property | Value |
|----------|-------|
| URL | `http://localhost:3000/graphql` |
| Method | `POST` |
| Content-Type | `application/json` |

All queries and mutations are sent to this single endpoint. There are no REST routes.

## Authentication

**There is no authentication and there will never be any.** The API is fully public. No tokens, no headers, no sessions. Every request is anonymous.

---

## Schema

### Queries

#### `pokemon(slug: String!): PokemonBase`

Returns a single Pokémon by its slug, or `null` if not found.

```graphql
query GetPokemon($slug: String!) {
  pokemon(slug: $slug) {
    id
    pokeId
    name
    slug
    weight
    imageUrl
    permalink
    typeNames
    stats {
      name
      baseStat
    }
  }
}
```

#### `pokemons(...): PokemonBaseConnection`

Returns a Relay cursor-paginated list ordered by `pokeId`.

```graphql
query ListPokemons(
  $first: Int
  $after: String
  $last: Int
  $before: String
  $search: String
  $pokemonType: String
) {
  pokemons(
    first: $first
    after: $after
    last: $last
    before: $before
    search: $search
    pokemonType: $pokemonType
  ) {
    nodes {
      id
      pokeId
      name
      slug
      imageUrl
      permalink
      typeNames
    }
    pageInfo {
      hasNextPage
      hasPreviousPage
      endCursor
      startCursor
    }
  }
}
```

Arguments:

| Argument | Type | Description |
|---|---|---|
| `first` | `Int` | Records to fetch (forward pagination) |
| `after` | `String` | Cursor — start after this position |
| `last` | `Int` | Records to fetch (backward pagination) |
| `before` | `String` | Cursor — fetch before this position |
| `search` | `String` | Case-insensitive substring match on `name` |
| `pokemonType` | `String` | Filter by type, e.g. `"fire"`, `"water"` |

---

### Types

#### `PokemonBase`

| Field | GraphQL type | Description |
|---|---|---|
| `id` | `ID!` | Relay global ID (base64-encoded) |
| `pokeId` | `Int!` | Numeric ID from PokeAPI |
| `name` | `String!` | Lowercase name, e.g. `"bulbasaur"` |
| `slug` | `String!` | URL-safe identifier, identical to `name` |
| `weight` | `Int!` | Weight in hectograms |
| `imageUrl` | `String!` | CDN artwork URL |
| `permalink` | `String!` | Virtual path: `"/pokemon/<slug>"` |
| `typeNames` | `[String!]!` | e.g. `["grass", "poison"]` |
| `stats` | `[PokemonStat!]!` | Array of stat objects |

#### `PokemonStat`

| Field | GraphQL type | Description |
|---|---|---|
| `name` | `String!` | Stat name, e.g. `"speed"`, `"attack"` |
| `baseStat` | `Int!` | Base stat value |

#### `PokemonBaseConnection` (Relay)

| Field | Type | Description |
|---|---|---|
| `nodes` | `[PokemonBase!]!` | Current page of results |
| `pageInfo` | `PageInfo!` | Cursor info for pagination |

#### `PageInfo`

| Field | Type |
|---|---|
| `hasNextPage` | `Boolean!` |
| `hasPreviousPage` | `Boolean!` |
| `endCursor` | `String` |
| `startCursor` | `String` |

---

## How the Frontend Consumes It

1. **Single entry point** — every request is a `POST` to `/graphql` with a JSON body `{ query, variables }`.
2. **Pagination** — use `first` + `after` for forward pagination. Pass `pageInfo.endCursor` as `after` to load the next page. Reset `after` to `null` when `search` or `pokemonType` changes.
3. **Detail pages** — route on `permalink` (e.g. `/pokemon/bulbasaur`), extract the slug from the URL, and call `pokemon(slug: $slug)`.
4. **Filtering** — `search` and `pokemonType` compose freely with each other and with pagination.
5. **No auth headers** — requests carry no `Authorization` header and no cookies.
