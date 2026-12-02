# Official Task catalogue

Category: tasks · Source: the FrendsPlatform GitHub organisation, non-archived `Frends.*`
repositories, read 2026-12-02 (107 repositories). Each repository is a family; one family ships
several NuGet packages, one per Task (`Frends.HTTP` holds `Frends.HTTP.Request`,
`Frends.HTTP.DownloadFile` and others).

## How to use it
- Pick the family here, then find the exact package and version on the tenant: MCP
  `search_task_packages` and `inspect_task`, or the Tasks page in the Control Panel. Import it with
  `import_task` on the person's confirmation.
- Task GUIDs are per tenant. This page has none on purpose; harvest them from the tenant
  (`generate_process.py --harvest`) before generating a Process file. `scripts/task_registry.json`
  holds GUIDs from the Frends marketplace tenant only.
- "Last push" is the repository's last commit. A family not touched since 2024 or earlier may not
  target the current .NET; check its README and `inspect_task` before you depend on it.
- A repository description that says "Legacy tasks, see readme" means Frends points to a newer
  family. Where one exists here, it is named in the Notes column; the README states the move.
- Prefer a dedicated Task over a Code shape or a raw HTTP call ([../guides/native-shapes-first.md](../guides/native-shapes-first.md)).

## HTTP, APIs and web

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.GraphQl` | 2026-10-27 |  |
| `Frends.HTTP` | 2026-12-02 |  |
| `Frends.OAuth` | 2026-11-19 |  |
| `Frends.PlatformApi` | 2026-11-25 | calls the Frends Platform API from a Process |
| `Frends.Soap` | 2026-12-01 |  |
| `Frends.Web` | 2026-03-20 | legacy (repository description); newer family: HTTP |

## Data formats and transformation

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.Avro` | 2026-11-03 |  |
| `Frends.CrossplatformJSON` | 2026-10-13 | legacy (repository description); newer family: JSON2 |
| `Frends.Csv` | 2026-10-13 | legacy (repository description); newer family: CSV2 |
| `Frends.CSV2` | 2026-10-19 |  |
| `Frends.Edifact` | 2026-09-29 |  |
| `Frends.Excel` | 2026-09-16 |  |
| `Frends.FixedWidthFlatFile` | 2026-11-27 |  |
| `Frends.Hl7v2` | 2026-10-20 |  |
| `Frends.Json` | 2026-10-13 | legacy (repository description); newer family: JSON2 |
| `Frends.JSON2` | 2026-10-30 |  |
| `Frends.Odf` | 2026-08-11 |  |
| `Frends.Pdf` | 2026-11-02 |  |
| `Frends.Regex` | 2026-10-29 |  |
| `Frends.Split` | 2022-06-22 | not updated since 2022 |
| `Frends.X12` | 2026-08-07 |  |
| `Frends.Xml` | 2026-03-20 | legacy (repository description); newer family: Xml2 |
| `Frends.Xml.Standard` | 2022-12-08 | not updated since 2022 |
| `Frends.Xml2` | 2026-11-09 |  |
| `Frends.ZIP` | 2026-11-09 |  |

## Files and transfer

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.As2` | 2026-10-09 |  |
| `Frends.As3` | 2026-10-09 |  |
| `Frends.As4` | 2026-10-09 |  |
| `Frends.Cobalt` | 2021-01-05 | not updated since 2021 |
| `Frends.Directory` | 2024-01-10 | not updated since 2024 |
| `Frends.File` | 2026-03-20 | legacy (repository description); newer family: Files |
| `Frends.File-jp` | 2020-02-03 | not updated since 2020 |
| `Frends.Files` | 2026-10-18 |  |
| `Frends.FTP` | 2026-10-30 |  |
| `Frends.Mllp` | 2026-11-06 |  |
| `Frends.SFTP` | 2026-11-18 |  |
| `Frends.Smb` | 2026-10-29 |  |

## Databases

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.CassandraDB` | 2026-07-22 |  |
| `Frends.GoogleBigQuery` | 2026-10-19 |  |
| `Frends.Hadoop` | 2023-09-22 | not updated since 2023 |
| `Frends.IBMDB2` | 2026-10-29 |  |
| `Frends.MicrosoftSQL` | 2026-11-12 |  |
| `Frends.MongoDB` | 2026-11-06 |  |
| `Frends.MySql` | 2026-11-18 | code moved to the CommunityHiQ MySQL repository |
| `Frends.ODBC` | 2026-08-19 |  |
| `Frends.Oracle` | 2026-11-27 |  |
| `Frends.PostgreSQL` | 2026-11-27 |  |
| `Frends.Redis` | 2026-12-01 |  |
| `Frends.Snowflake` | 2026-11-18 |  |
| `Frends.Sql` | 2026-03-20 | legacy (repository description); newer family: MicrosoftSQL (or the database's own family) |

## Messaging and events

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.AmazonKinesis` | 2026-07-16 |  |
| `Frends.AmazonSQS` | 2026-11-19 |  |
| `Frends.AMQP` | 2026-07-20 |  |
| `Frends.AzureEventHub` | 2026-10-01 |  |
| `Frends.AzureServiceBus` | 2026-10-13 | legacy (repository description) |
| `Frends.CrossplatformServiceBus` | 2026-09-18 |  |
| `Frends.GooglePubSub` | 2026-10-29 |  |
| `Frends.Kafka` | 2026-11-03 |  |
| `Frends.MQTT` | 2026-11-27 |  |
| `Frends.Opcua` | 2026-07-23 |  |
| `Frends.RabbitMQ` | 2026-11-27 |  |
| `Frends.ServiceBus` | 2026-10-13 | legacy (repository description) |

## Cloud storage and services

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.AmazonCloudWatch` | 2026-12-02 |  |
| `Frends.AmazonDynamoDb` | 2026-11-05 |  |
| `Frends.AmazonS3` | 2026-11-25 |  |
| `Frends.AzureBlobStorage` | 2026-08-21 |  |
| `Frends.AzureDataLake` | 2026-10-19 |  |
| `Frends.AzureTableStorage` | 2026-11-04 |  |
| `Frends.GoogleCloudStorage` | 2026-10-20 |  |
| `Frends.GoogleDrive` | 2026-10-30 |  |
| `Frends.GoogleSheets` | 2026-07-20 |  |

## Business applications

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.Confluence` | 2026-08-21 |  |
| `Frends.HubSpot` | 2026-10-27 |  |
| `Frends.IBMMaximo` | 2026-07-23 |  |
| `Frends.Jira` | 2026-12-02 |  |
| `Frends.MicrosoftDynamics` | 2023-08-09 | not updated since 2023 |
| `Frends.MicrosoftDynamics365` | 2026-11-09 |  |
| `Frends.Odoo` | 2026-11-27 |  |
| `Frends.OracleFusion` | 2026-08-07 |  |
| `Frends.Salesforce` | 2026-12-02 |  |
| `Frends.SAPConnector` | 2022-12-08 | not updated since 2022 |
| `Frends.SapSuccessFactors` | 2026-09-30 |  |
| `Frends.ServiceNow` | 2026-12-02 |  |
| `Frends.Shopify` | 2026-11-11 |  |
| `Frends.Tableau` | 2024-10-11 | not updated since 2024 |
| `Frends.VismaFivaldi` | 2024-12-03 | not updated since 2024 |
| `Frends.VismaNetvisor` | 2024-12-03 | not updated since 2024 |
| `Frends.Workday` | 2023-11-30 | not updated since 2023 |

## Mail, chat and social

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.Exchange` | 2026-09-18 |  |
| `Frends.Facebook` | 2026-10-13 |  |
| `Frends.IMAP` | 2026-10-20 |  |
| `Frends.Instagram` | 2026-10-27 |  |
| `Frends.LinkedIn` | 2026-11-27 |  |
| `Frends.MicrosoftTeams` | 2026-11-12 |  |
| `Frends.Slack` | 2026-12-02 |  |
| `Frends.SMTP` | 2026-11-27 |  |

## Security and utilities

| Family | Last push | Notes |
| --- | --- | --- |
| `Frends.CData` | 2022-08-31 | not updated since 2022 |
| `Frends.CertificateStore` | 2020-08-31 | not updated since 2020 |
| `Frends.Cryptography` | 2026-07-20 |  |
| `Frends.LDAP` | 2026-10-30 |  |
| `Frends.OpenAI` | 2026-11-26 | OpenAI calls from a Process; compare with the native [AI Connector](../shapes/ai-connector.md) shape |
| `Frends.Pgp` | 2026-07-24 |  |
| `Frends.PowerShell` | 2026-10-20 |  |
| `Frends.Python` | 2026-07-24 |  |
| `Frends.Radon` | 2018-03-09 | not updated since 2018 |
| `Frends.TestTask` | 2026-10-12 | Frends' CI test package; not for Processes |
| `Frends.Utilities` | 2026-11-12 |  |

## Source of truth
- `https://github.com/FrendsPlatform` (repository list and READMEs)
- MCP `search_task_packages` for what the tenant can import
