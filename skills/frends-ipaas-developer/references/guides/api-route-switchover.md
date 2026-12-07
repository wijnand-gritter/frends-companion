# Guide: moving a live API endpoint without downtime

Baseline: Frends 6.4, confirmed on 6.4.0.1164 in Development and Production (December 2026).

Use this when a live API operation has to leave its OpenAPI spec while callers keep using the same
URL, for example to replace a spec with one on a shorter server URL. Frends will not let you change
a spec's server URL, and it will not let a new spec overlap an existing one, so the spec cannot be
swapped in place. A temporary HTTP trigger on the same route carries the traffic in between.

## The platform facts it rests on

- A route belongs to the active trigger. An API trigger and an HTTP trigger can be deployed on the
  same path in the same Agent Group; only the one whose triggers are active receives requests.
  Deactivating one Process and activating the other moves the route without a deployment, and the
  spec can stay in place while that happens.
- The server URL of a spec cannot be changed in a new version: `Server url can not be modified`.
- A new spec whose server URL overlaps an existing one is refused, even in Development while the
  old spec runs in Production: `The server url is already in use by other OpenAPI Specifications
  (/api/v1/projects/hours)` for a new spec on `/api/v1/projects`. API specs belong to the tenant,
  not to one Environment.
- An HTTP trigger with `auth: ApiPolicy` is protected by API Policies like an API operation, so the
  caller keeps its API key. In the confirmed case the caller's existing key was accepted on the HTTP
  route without a change to the caller.

## Building the bridge

1. Copy the live Process as a new, unlinked Process: `create_process_draft` with the Development
   `deploymentId` and `mode: "new"`, named after the endpoint with ` (bridge)`.
2. Replace the start shape: remove the API trigger, add `process_add_http_trigger` with the same
   route (`api/v1/...`, without a leading slash), the same method, `auth: "ApiPolicy"` and the same
   `allowedSchemes`, and connect it to the first shape.
3. Replace every read of the spec-parsed body. The API trigger parses the request into
   `#trigger.data.body.<field>` from the spec; on the HTTP trigger read
   `JObject.Parse((string)#trigger.data.httpBody)` instead.
4. Read every shape. `validate_process` does not catch a leftover `#trigger.data.body` because
   `#trigger` is dynamic: it compiles and fails at run time. Check Tasks, Code shapes, Decisions
   and error responses, not only the mapping.
5. If the API operation relied on the spec to reject bad requests, add that validation to the
   bridge, for example a JSON Validate Task on `httpBody`. A Process that already validates
   `httpBody` itself loses nothing.
6. Promote with `activate: false`. While the old Process is active in that Agent Group, the bridge
   must stay inactive.

## Switching over, per Environment

1. Deploy the bridge with triggers inactive. This changes nothing for callers and can be done in
   working hours.
2. Check that the caller's key is valid for the bridge's route under API Policies.
3. Deactivate the old Process, then activate the bridge. The gap is the time between the two
   clicks; in the confirmed Production switch the last call on the old Process and the first on
   the bridge were 47 seconds apart, with no deployment in between.
4. Send one call that the target system rejects on content, such as an unknown item code, rather
   than a real booking, and read the instance: its trigger name shows the bridge.
5. Rolling back is the same two switches the other way.

Requests refused or unrouted during the gap leave no Process Instance. Only the caller's log shows
them, so ask the calling team to check it for the minute of the switch.

## Afterwards

Once no Environment uses the old spec, delete it and create the new spec on the new server URL.
Prepare and test it before that moment on a temporary server URL (for example
`/api/v1/projects-next`), generated from the same source so that the final file differs in the
server line only. The server URL cannot be changed afterwards, so the final spec is created fresh.

### Linking the existing Processes
MCP has no tool that adds an API trigger tied to an operation, and an edit through MCP would turn
the trigger into a plain HTTP trigger. Linking is a step in the editor: in each existing Process,
replace the start with an API trigger chosen from the new spec's operation and save. The new
version carries that operation in `openApiDocument`, with `basePath` set to the spec's server URL
and `routeTemplate` set to server URL plus path, which is how API Management sees it as linked.
Query and path parameter names that stay the same keep working without changes. For operations
that have no Process yet, use Create process in API Management and deploy the result inactive.

### Switching back, in this order
1. Deploy the linked version to every Agent Group where the bridge runs, inactive.
2. Per Environment: deactivate the bridge, activate the linked Process, test with a real key.
3. Only when step 2 is done everywhere, delete the bridge Process.

Deleting a Process removes it from every Agent Group, Production included. On 7 December 2026 the
bridge was deleted in Development while it still served Production; ServiceNow got 404 for about
half an hour until the linked Process was deployed to CloudProd. Never delete a Process to tidy up
Development while another Environment still routes traffic to it.

A caller's API Policy may keep admitting it after the old spec is deleted; on conclusionict the
existing key was accepted on the linked Process at once. Confirm this with one real call per
caller rather than assuming it, because a refusal leaves no Process Instance.

### Probing routes
Without a key, a route answers 401 when an active trigger serves it and 404 when none does, which
checks every route of a spec in seconds. In a loop over `"METHOD /path"` strings, run it under
`bash -c`: zsh does not split an unquoted variable into words, so `set -- $item` leaves the method
and path in one argument and every route seems to return 404.

## Source of truth
- Confirmed on conclusionict, Frends 6.4.0.1164, 7 December 2026: switch-over in Development and
  Production with live caller traffic, both error texts from API Management, the switch back to
  linked Processes and the outage caused by deleting the bridge.
- [../concepts/api-management.md](../concepts/api-management.md),
  [../triggers/http.md](../triggers/http.md), [../triggers/api.md](../triggers/api.md).
