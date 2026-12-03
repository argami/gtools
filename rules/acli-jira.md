---
requires: acli
---
## Jira with acli

Before creating or editing a ticket, ask for missing required fields (project key, type, summary), one question at a time; never invent them.

- Create: `cd /tmp && acli jira workitem create --generate-json`, fill `workitem.json` (the `description` must be Atlassian Document Format, plain strings render badly), then `acli jira workitem create --from-json <file>`.
- Edit: `acli jira workitem edit --generate-json`, put `issues: ["KEY"]` inside the JSON (do not combine `--key` with `--from-json`), then `acli jira workitem edit --from-json <file> --yes`.
- Other: `acli jira workitem view|search|assign|transition`, `acli jira workitem transition --key K --status "S" --yes`.
