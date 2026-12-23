# TODO

## Planned

## Backlog

### OpenSearch

- [ ] Review permissions for `nifi` and `cogstack_pipeline` before deploying to a shared enterprise cluster.
  - The shared [`cogstack_ingest` role](apps/opensearch/security/roles.yml) currently allows reads, index creation and document writes across `*`.
  - Consider limiting index creation and document writes to `cogstack_*` and `nifi_*`. Decide whether to limit reads to approved source indices.
  - Check compatibility with [NiFi templates](apps/nifi/user_templates/) that use unprefixed or dynamically generated index names.

## Ideas
