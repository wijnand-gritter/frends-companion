# HTTP Trigger

**Category:** trigger · **Baseline:** Frends 6.2

## Purpose
Handles an incoming HTTP request at a route, without the full OpenAPI/API-management layer of the
[API Trigger](api.md). Use it for simple HTTP endpoints, webhooks, and callbacks.

## Configuration (confirmed keys)
`routeTemplate`, `httpMethod`, `allowedSchemes`, `auth`, `corsEnabled`, `allowedOrigins`, `isPrivate`.

## Expressions and references
Read the request through `#trigger` (e.g. `#trigger.data.httpBody`). For an immediate response while
the Process keeps working (e.g. before a [Checkpoint](../shapes/checkpoint.md)), use an
[Intermediate Return](../shapes/intermediate-return.md).

## Authentication and routes (confirmed on 6.4.0.1164)
- `auth` defaults to `ApiPolicy`: the route is protected by API Policies, like an API operation, and
  answers 401 until a policy grants access to it.
- The route `api/v1/...` (no leading slash) serves the same URL as an API operation on server
  `/api/v1/...`. Both can be deployed in one Agent Group; the active one receives the requests.
  That makes an HTTP trigger a temporary stand-in for an API operation:
  [../guides/api-route-switchover.md](../guides/api-route-switchover.md).
- Replacing an API trigger with an HTTP trigger: read the body with
  `JObject.Parse((string)#trigger.data.httpBody)` wherever the Process read
  `#trigger.data.body.<field>`. `validate_process` does not flag a leftover `#trigger.data.body`,
  because `#trigger` is dynamic; it fails at run time.

## Serialization
JSON `Type` 0, `SelectedTypeId: "HttpTrigger"`. Confirmed `config` keys: `routeTemplate`,
`allowedSchemes`, `auth`, `corsEnabled`, `allowedOrigins`, `httpMethod`, `isPrivate`. See
[../process-file-format/triggers-encoding.md](../process-file-format/triggers-encoding.md).

## Source of truth
`https://docs.frends.com/reference/triggers/http-trigger.md`
