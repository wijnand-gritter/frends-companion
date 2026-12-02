# Agent and Agent Group

**Category:** concept · **Baseline:** Frends 6.2

## Purpose
An **Agent** is the runtime executable that actually runs Processes — on a server, on-premises, in
the cloud, or close to the data it needs. Agents are organized into **Agent Groups**.

## Key facts
- A Process is deployed to an **Agent Group**; the Agents in that group execute it.
- Frends ships at minimum a Development [Environment](environment.md) with a Cloud Agent, so light
  testing needs no own hardware; anything beyond light testing should run on your own Agent.
- This central-management / distributed-execution split is core to Frends as a hybrid iPaaS.
- An Agent Group belongs to exactly one Environment and has a framework flag (`isCrossPlatform`);
  the Process target framework must match it to deploy.
- Agent Group IDs are needed for deploys and for listing [Process Instances](process-instance.md)
  via the Platform API (see [../guides/cli_tool_reference.md](../guides/cli_tool_reference.md)).

## Changed in 6.3
- **Agent Registration Mode** replaces the old toggle: an Agent Group is explicitly one of
  Self-Hosted Agent, Cloud Agent, Kubernetes Deployment, or Kubernetes StatefulSet.
- On-premise **Cross-platform Agents require .NET Runtime 10.0.5 or newer** from 6.3 onwards, and
  10.0.7 or newer from 6.3.1. The Windows Agent and the Management Web Portal need the .NET 10
  hosting bundle. Cloud Agents include .NET 10.
- Legacy Agent Groups can no longer be created.
- Process execution tracing and metrics can be exported to OpenTelemetry.
- Remote Subprocess execution is re-architected (Agent-specific sessions with batching) for
  high parallel loads - a behaviour-neutral performance change.
- 6.3.3: API Passthrough Triggers and gateway Agents stream the backend response to the caller
  instead of reading it fully into memory first, so server-sent events and large downloads pass
  through as they arrive (release notes 6.3.3).
- 6.3.3: the Web Portal can read the caller's address from the `X-Forwarded-For` header of trusted
  reverse proxies, so IP allowlists for Platform Application and OAuth tokens work behind a proxy
  or load balancer. It is off by default (release notes 6.3.3).
- 6.3.3: those IP allowlists accept IPv6 and CIDR ranges, such as `10.0.0.0/8` or
  `2001:db8::/32`, besides an address with a subnet mask. IPv6 callers are no longer matched
  through a reverse DNS lookup (release notes 6.3.3).
- 6.3.3: Agents on Azure Service Bus fetch queue-scoped access tokens from the Web Portal at
  startup with a bootstrap key. Coming from 6.3.2 or earlier, download each Agent's configuration
  or Kubernetes files again (release notes 6.3.3, docs).
- 6.4 drops the Legacy Agent; see below.

## Agent operations
- Settings files are read in order `appsettings.json`, `appsettings.production.json`,
  `secrets/appsettings.secrets.json`, later ones overriding earlier ones. An install overwrites
  `appsettings.json` and the secrets file, so lasting changes go in `appsettings.production.json`,
  which you create yourself next to `appsettings.json`. Changes apply on an Agent restart (docs).
- An Agent Group with several Agents needs `AgentDatabaseConnectionString` (set in the Agent Group
  view, the same for every Agent) or `SharedStateStore` to run Schedule and File Triggers.
  Without either, state stays in per-Agent SQLite and only the Primary Agent
  (`IsLimitedAgent: false`) runs Schedule, File and Conditional Triggers (docs).
- Messages that do not fit the message bus travel through `LargeMessageStoreUri` (docs). The
  limit is 200 KB (community notes, from the Technical details for Frends Agent page).
- Azure Service Bus needs outbound 443, 5671 and 5672. When 5671 and 5672 cannot be opened, add
  `;TransportType=AmqpWebSockets` to the connection string to use 443 (community notes, from the
  Agent connectivity requirements page). The settings page lists only the `UseAmqpWebSockets`
  flag under `AzureServiceBusSasTokenConfiguration` (docs).
- HTTP Trigger Basic authentication does not work on Cloud Agents (community notes, from the HTTP
  Trigger page). Use an API Policy instead.
- Synchronize agents, a button on the Agent Group view, makes all active Agents refresh deployment
  caches, reload active Process configurations and update Environment Variables without a service
  restart (community notes, from the Agent Groups page). No page read says when synchronisation
  otherwise happens.

## Changed in 6.4
- The Legacy Agent and its installer are gone. A tenant that still has Legacy Agents is not updated
  to 6.4: move its Agent Groups to the Cross-platform Agent first.
- Processes compile for .NET 10 only. A Process version compiled for .NET Framework 4.7.1 can no
  longer be deployed; the next save compiles it for .NET 10.
- On-premises Cross-platform Agents need .NET Runtime 10.0.7 or newer. The Windows Agent installer
  checks for the .NET and ASP.NET Core runtimes first.
- [Certificates](certificates.md) are managed per Agent Group and installed on every Agent in it,
  on Agents of 6.4 or newer.
- The Agent honours `X-Forwarded-Host` and `X-Forwarded-Proto` only from trusted proxies
  (`ForwardedHeaders:KnownProxies`, `ForwardedHeaders:KnownNetworks`), for the URLs it returns for
  OpenAPI and the MCP Trigger. The RFC 7239 `Forwarded` header is no longer read.
- Each Agent Group's RabbitMQ user reads only its own Agent Group's queues.
- Unauthenticated and unmatched HTTP requests are logged at most 10 per minute per endpoint, method
  and status, and 100 per minute in total.

### Self-hosted installations (6.4)
These matter only where your organisation runs the Agents or the Web Portal itself; a Frends
cloud tenant handles them for you.
- Run the database initializer for the ConfigurationStore and LogStore databases. It adds the
  certificate tables and removes the database step-logging tables, and it logs to the console
  only. It can now set up PostgreSQL with fewer privileges.
- log4net is removed. The Log Service reads the `Logging` section of `appsettings.json`
  (`PathFormat`, `RetainedFileCountLimit`, `FileSizeLimitBytes`).
- Agents on Azure Service Bus get their access tokens from the Web Portal with a one-time bootstrap
  key, as from 6.3.3. Coming from 6.3.2 or earlier, download each Agent's configuration or
  Kubernetes files again. RabbitMQ Agents are not affected.
- The unauthenticated request log limits are set with
  `HttpLoggingOptions:UnauthenticatedRequestsPerEndpointPerMinute` and
  `HttpLoggingOptions:UnauthenticatedRequestsPerAgentPerMinute`.
- A `PlatformJwtAllowedIps` entry with only `IpAddress` set used to admit every IPv4 caller. Fixed
  in 6.4.0; check such entries on an older installation.

## Source of truth
`https://docs.frends.com/hybrid-integration-architecture/frends-runtime.md`,
`https://docs.frends.com/reference/architecture/agent-application-settings.md`,
`https://docs.frends.com/release-notes/frends-6.3/version-6.3.3.md`
