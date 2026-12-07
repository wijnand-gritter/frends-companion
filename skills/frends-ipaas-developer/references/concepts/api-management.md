# API Management

**Category:** concept · **Baseline:** Frends 6.2

## Purpose
API management is built into Frends and always included. Provide an OpenAPI specification, link a
[Process](process.md) to each endpoint, and the Process becomes the implementation behind the API,
secured through the platform.

## Key facts
- Pair with the [API / HTTP Trigger](../triggers/api.md), which exposes the request as
  `#trigger.data.*`.
- API Policies handle authentication (API keys, OAuth, Basic), logging, and throttling per endpoint.
- The embedded OpenAPI contract is stored in the trigger config (`openApiDocument`); see
  [../process-file-format/confirmed-shape-parameters.md](../process-file-format/confirmed-shape-parameters.md).

## Server URLs, routes and callers (confirmed on 6.4.0.1164)
- API specs belong to the tenant, not to an Environment. A new spec whose server URL overlaps an
  existing one is refused, also in Development while the old spec only runs elsewhere:
  `The server url is already in use by other OpenAPI Specifications (/api/v1/projects/hours)` for
  a new spec on `/api/v1/projects`. Choose base paths one level deeper than needed
  (`/api/v1/projects/hours`), so a sibling can be added later.
- A new version of a spec cannot change its server URL: `Server url can not be modified`. Moving
  live operations to another base path means a new spec; see
  [../guides/api-route-switchover.md](../guides/api-route-switchover.md).
- A route belongs to the active trigger. An API trigger and an HTTP trigger on the same path can
  both be deployed in one Agent Group; activating one and deactivating the other moves the route
  without a deployment.
- HTTP triggers with `auth: ApiPolicy` (the default) are protected by API Policies too, so an HTTP
  trigger is not a public endpoint unless its route is given public access.
- The Process sees which API key identity admitted the request: `#trigger.data.username`,
  `#trigger.username` and `#trigger.claimsprincipal.Identity.Name` all carry its name. Two keys in
  two identities gave two names, which makes a per-caller rule possible, such as a DMN table from
  identity name to the caller's administrations. The test did not separate the key's name from the
  identity's name, so name both after the caller.
- The API key header itself reaches the Process in `#trigger.data.header`. Never promote or log the
  headers as a whole.
- A request the policy refuses (401), or that no active trigger serves, creates no Process
  Instance. Only API Monitoring or the caller's log shows it.
- Linking an existing Process to a new spec is an editor step: replace its start with an API
  trigger from the operation. MCP cannot add an API trigger; see
  [../guides/api-route-switchover.md](../guides/api-route-switchover.md).
- A Process created from an operation in API Management is invisible to MCP `list_processes` until
  it is deployed. Open it in the editor to get a draft, or deploy it, before MCP can work on it.

## Passthrough APIs (docs)
- A Passthrough API forwards a request on a Frends API endpoint to a target URL in another system,
  with no Process behind it. It runs on cross-platform Agents only.
- Passthrough requests show in API Monitoring but are not Process executions, so they do not appear
  as Process Instances. Look for a failed call in API Monitoring, not in the Process list.
- API Policies still control access to the Frends endpoint. Backend credentials go in the
  Passthrough header configuration.
- Header actions: `Add` appends the header and keeps any existing one with the same name;
  `Overwrite` replaces the caller's value; `Remove` strips it. For example, `Overwrite`
  `Authorization` with `Bearer {{#env.Crm.Token}}` so the caller's token never reaches the backend.
- Target URL sections take text, Handlebars with C#, `#env` and `#api` values (`#api.BasePath`,
  `#api.OperationPath`, `#api.QueryParameters.id`). `All operations` proxies the whole base path.
- 6.3.3: Passthrough Triggers and gateway Agents stream the backend response instead of buffering
  it, so server-sent events and large downloads pass through as they arrive (release notes 6.3.3).

## Authentication order in a policy (docs)
A policy tries the methods it has configured in a fixed order: OAuth token, then API key, then
public access. A parseable OAuth token is final: insufficient claims reject the request even with a
valid API key. An unparseable token is skipped. A valid OAuth token sent to a policy without OAuth
can give 403 even with a valid API key.

## Changed in 6.3 (API Policy migration)
- API key **header names are configurable per API Policy** - previously fixed to
  `Authorization: Apikey` / `x-apikey` / spec-defined headers. Existing rulesets are migrated.
- A Process whose OpenAPI spec declares OAuth but that matched an API-key ruleset now accepts
  **both** methods after migration (previously OAuth-only). Review policies where that widening
  matters.
- The migration can fail when the OpenAPI spec and the deployed Process disagree - align them
  before upgrading.
- 6.3.3 fixed a policy rejecting a request whose credentials it does not accept instead of falling
  back to its next authentication method, such as an API key, OAuth or public access. Before 6.3.3
  a request could fail on the first method even when a later one would have admitted it
  (release notes 6.3.3).
- 6.3.3 fixed public access being granted on Agent Groups not selected for public access. Policies
  that target an Environment a user cannot access are hidden from that user, and users can no
  longer change or delete policies their tag or Environment rules exclude (release notes 6.3.3).

## Changed in 6.4
- Deploying an API to an Agent Group is rejected while another API deployed there still links one of
  its Processes. Unlink or undeploy the other API first.
- HTTP and API Trigger credential headers, cookies and query parameters are masked in Process logs
  ([../guides/debugging.md](../guides/debugging.md)).
- HTTP Triggers can authenticate callers by client certificate against managed issuer certificates
  ([certificates.md](certificates.md)).

## Conventions (Frends best practices collection)
- Name an API after the business capability it exposes, never the backend system behind it.
- Design first: the OpenAPI specification is agreed before the Process is built.
- Deploy an API and its linked Processes together; operate APIs from Test and Production.
- Decide the versioning approach when the API is created: some API properties cannot be changed in
  place afterwards.

## Source of truth
`https://docs.frends.com/frends-development/api-management.md`,
`https://docs.frends.com/reference/api-management/passthrough-apis.md`,
`https://docs.frends.com/reference/api-management/api-policies.md`,
`https://docs.frends.com/release-notes/frends-6.3/version-6.3.3.md`
