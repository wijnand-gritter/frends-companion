# Guide: testing an HTTP or API trigger

How to call a deployed HTTP or API trigger to test it, without writing curl by hand. The script is
`scripts/frends-endpoint-test.sh`; its `--help` lists every option.

## Before you call
- The Process is deployed to the Agent Group you call, and its trigger is active. An inactive HTTP
  endpoint answers 404, as an unknown route does. On the MCP route, `create_process_from_draft` with
  `activate: true` or `deploy_process` with `activation: activate` switches it on.
- Calling the endpoint runs the Process. Treat it like `start_process` or `frends-deploy.sh run`:
  only on the person's confirmation, and never against a Production Agent Group without one.
- Know the route (`api/orders/v1/orders`) and, for an API behind an API Policy, the key header name
  the policy uses. Header names are set per policy (6.3.3 and later), so there is no safe default.

## Run it
1. Dry run: the script prints the URL it builds from the Agent Group's Agent, the method, the
   headers with the key masked and the body. Nothing is called.
   ```bash
   bash scripts/frends-endpoint-test.sh --path api/orders/v1/orders --method POST \
     --body-file samples/order.json --key-env ORDERS_API_KEY --key-header x-api-key
   ```
2. The same command with `--confirm` calls it. The key is read from the named `.env` variable and
   sent through a header file, so it never shows on a command line or in the output.
3. Read the result: status, time, the headers that matter and the body (2,000 characters unless
   `--full`). The exit code is 0 on a 2xx.
4. Open the Process Instance for the run (MCP `get_process_instances`, or `frends-instances.sh
   list`) to see each step.

## Reading the answer
| Status | Usually means | Check |
| --- | --- | --- |
| 200 to 299 | The Process ended in a Return | the body against the API specification |
| 400 | The trigger or the Process rejected the input | the request body and the Process's validation |
| 401, 403 | The API Policy refused the call | the policy on the route, the key header name, the key |
| 404 | Unknown route, or the Process is not deployed or not active on this Agent Group | the route, the deployment, the activation |
| 500 | The Process ended in a Throw or failed | the Process Instance and [error-reference.md](error-reference.md) |
| 502, 503, 504 | The Agent was busy or starting the Process | the script retries once after 10 s (`--retries`) |
| timeout | The Process runs longer than `--timeout` | a long Process should answer early (Intermediate Return) |

## Agent address
The script takes the first Agent's `url` of the Agent Group over HTTPS, for example
`https://<tenant>-dev-agent.frendsapp.com`. With several Agents behind a load balancer, or a gateway
Agent in front, pass `--base-url` with that address instead, as clients would.

## Related
- [deployment.md](deployment.md) for deploying and activating.
- [../concepts/api-management.md](../concepts/api-management.md) for API Policies and keys.
- [debugging.md](debugging.md) for reading Process Instances.
