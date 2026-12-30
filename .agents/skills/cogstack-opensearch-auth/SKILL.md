---
name: cogstack-opensearch-auth
description: Trace or change CogStack OpenSearch users, passwords, role mappings and index permissions in Helm/k3s or Docker Compose. Use for NiFi bulk 401/403 errors, Dashboards login and workspace access, or differences between bootstrap configuration and a running cluster.
---

# CogStack OpenSearch access

Identify the deployment, caller and target cluster first. Run repository commands
from the project root. Check the actual kubectl context and namespace before
reporting live state. A local development cluster may differ from the user's.

## Accounts and access

Read [roles.yml](../../../apps/opensearch/security/roles.yml) for actions and
[roles_mapping.yml](../../../apps/opensearch/security/roles_mapping.yml) for
users and backend roles. The Helm chart links to this same policy.

| OpenSearch user | Password variable | Bootstrap mapping and purpose |
| --- | --- | --- |
| `nifi` | `OPENSEARCH_NIFI_PASSWORD` | `cogstack_ingest` for NiFi controller services |
| `cogstack_pipeline` | `OPENSEARCH_PIPELINE_PASSWORD` | `cogstack_ingest` for independent ingestion clients |
| `cogstack_user` | `OPENSEARCH_ANALYST_PASSWORD` | `cogstack_access` and `kibana_user` for analysts |
| `kibanaserver` | `OPENSEARCH_KIBANA_PASSWORD` | `kibana_server` for the Dashboards server connection |
| `admin` | `OPENSEARCH_ADMIN_PASSWORD` | k3s loader adds `all_access` when configured |

- Keep both ingestion accounts on `cogstack_ingest`. Its cluster permissions are
  `indices:data/write/bulk`, `cluster_composite_ops_ro` and `cluster:monitor/main`
  (NiFi verifies with `GET /`). Its index actions are `create_index`, `read` and
  `index` on `*` so ingestion can use unprefixed names. The `index` action group
  allows indexing and updates without the document deletion rights of `write`.
- Analyst reads cover `nifi_*` and `cogstack_*`. Check the actual index name if
  ingestion succeeds but the analyst cannot find data. For saved objects,
  check [workspace access](../../../apps/opensearch-dashboards/README.md#workspaces-and-access)
  separately. Dashboards uses workspace collaborators with multi-tenancy off.
- NiFi's own UI login and `nifi-auth` Secret are separate. Configure Basic auth
  in the exact `ElasticSearchClientServiceImpl` referenced by the processor.
  Imported flows can retain an old username or host and omit sensitive values.

## Bootstrap and password changes

Use [one variable per setting](../cogstack-deployment-standards/SKILL.md#one-variable-per-setting).
The [Dashboards Compose base](../../../apps/opensearch-dashboards/docker/docker-compose.base.yml),
Docker bootstrap and K3s loader all use `OPENSEARCH_KIBANA_USER` and
`OPENSEARCH_KIBANA_PASSWORD` from `deployment/env/authentication.env` or
`COGSTACK_AUTH_ENV_FILE`. Keep these names in every mode, including development.

**Helm/k3s.** The [loader](../../../deployment/scripts/security/load_opensearch_auth.sh)
reads the namespace from `deployment/env/general.env`. Check for exported overrides
without printing credentials. The loader skips optional users with empty passwords.

- `make -C deployment install opensearch-stack` normally loads Dashboards auth
  before OpenSearch. `opensearch-security-bootstrap` seeds an empty Security
  index. The loader skips an existing bootstrap Secret.
- `make -C deployment k3s-load-auth opensearch-dashboards` updates `dashboards-auth`
  and preserves its existing cookie key. After rotating `kibanaserver` in
  OpenSearch, match the new password here and restart the Dashboards Deployment
  so it reloads the Secret. For `nifi`, update the controller service instead.

**Docker Compose.** The [bootstrap script](../../../apps/opensearch/security/bootstrap.sh)
uses an admin certificate on an empty Security index. It uses the optional NiFi,
pipeline and analyst passwords above and creates no password-based admin.
Development uses bundled Security users. Keep the shared sample password aligned
with the bundled Dashboards account.

**Existing clusters.** Apply authorized password or policy changes through
OpenSearch Security in Dashboards or its REST API. Keep future bootstrap
settings in sync. Recreating Secrets or running `make prepare` leaves the
persisted Security index intact. Avoid deleting PVCs for an access issue.

## Diagnose the failing request

Test the same identity from the affected client. With the default k3s service
and namespace, this command prompts for the password without putting it in history.

```bash
kubectl -n cogstack exec -it cogstack-nifi-0 -- curl -sS -i --noproxy '*' -u nifi \
  http://opensearch-cluster-master:9200/_plugins/_security/authinfo
```

Use the HTTPS `/opensearch/` gateway externally. Compose uses HTTPS internally.
Check `user_name`, `roles` and `backend_roles` in [authinfo](https://docs.opensearch.org/3.10/security/api/authentication/auth-info/).
A successful curl tests the supplied password only.

- **401** — Check the active client service, stored password, endpoint and
  any `HEADER:Authorization` override. Correlate the failure with OpenSearch
  logs. Additional permissions cannot fix missing or rejected credentials.
- **403** — Identify the denied action and index. Compare the effective roles
  with `GET /_plugins/_security/api/roles/{role}` and
  `GET /_plugins/_security/api/rolesmapping/{role}` as an authorized admin.
- **Bulk requests** — Inspect per-item errors even on HTTP 200. Use the
  [Compose smoke test](../../../.github/workflows/docker_smoke_opensearch.yml)
  for a disposable write test and the [Helm login test](../../../.github/workflows/helm_smoke_logins.yml)
  for gateway and Dashboards checks. Keep passwords, hashes, authorization
  headers and document contents out of diagnostic output.
