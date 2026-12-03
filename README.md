<div align="center">

<img src="assets/gtools-banner.png" alt="gtools — Agentic development for real workflows" width="100%" />

# gtools

### AI-powered development workflows for Claude Code

**Orchestrate agents · Automate reviews · Streamline Git · Ship with confidence**

[![Claude Code](https://img.shields.io/badge/Claude_Code-Plugin-8B5CF6?style=flat-square)](https://claude.ai/code)
[![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)
[![GitHub](https://img.shields.io/badge/GitHub-argami%2Fgtools-181717?style=flat-square&logo=github)](https://github.com/argami/gtools)

**[Get started](#quick-start) · [Skills](#at-a-glance) · [Contribute](#contributing)**

</div>

---

**gtools** is a collection of seven skills for [Claude Code](https://claude.ai/code). Its core is a **review loop around your pull requests**; the rest are helpers that fit around it.

- **The review loop** (`review/`): hooks make Claude run a code review before every commit, wait for your automated PR reviewer after every push, fix the unresolved threads, and resolve them. You stay in control: each loop stops after 3 cycles and asks.
- **Git helper** (`git/`): squash a branch into one commit, only after showing you the plan and getting a yes.
- **Orchestration** (`orchestration/`): `team-lead` runs a whole `tasks.md` plan with two developer agents and a reviewer agent, in parallel worktrees, with linear history. See [the example plan](skills/orchestration/team-lead/examples/tasks.md).
- **Productivity** (`productivity/`): `update_timesheets` is unrelated to GitHub. It fills BambooHR timesheets and is included because it is part of the author's daily workflow; skip it if you don't use BambooHR.

Designed to reduce repetitive coordination while keeping review gates and explicit approvals where they matter.

```text
edit code ─► commit ──► pre-commit-review (hook blocks until reviewed)
                │
                └─► push ──► post-push-review (waits for the PR reviewer, fixes threads, pushes again)
```

## At a glance

### Review

| Skill | What it does |
|:--|:--|
| [**pre-commit-review**](skills/review/pre-commit-review/SKILL.md) | Run a review-and-fix loop before allowing a commit. |
| [**post-push-review**](skills/review/post-push-review/SKILL.md) | Watch CI review results, fix reported issues, and push again. |
| [**list-unresolved-comments**](skills/review/list-unresolved-comments/SKILL.md) | List unresolved review threads on the current pull request. |
| [**resolve-comments**](skills/review/resolve-comments/SKILL.md) | Resolve unresolved or outdated pull-request review threads in bulk. |

### Git

| Skill | What it does |
|:--|:--|
| [**squash-branch**](skills/git/squash-branch/README.md) | Consolidate branch commits into one after showing a plan and obtaining approval. |

### Orchestration

| Skill | What it does |
|:--|:--|
| [**team-lead**](skills/orchestration/team-lead/README.md) | Coordinate two developers and a reviewer with task dependencies, worktrees, and linear merges. |

### Productivity

| Skill | What it does |
|:--|:--|
| [**update_timesheets**](skills/productivity/update_timesheets/README.md) | Calculate and submit BambooHR timesheet entries (unofficial endpoint and session cookie: use at your own risk). |

> [!NOTE]
> The pre-commit and post-push hooks run in an active Claude Code workflow. They are not a replacement for your repository's CI policies or human approval requirements.

## Quick start

### Prerequisites

- [Claude Code](https://claude.ai/code) (CLI or desktop)
- [Git](https://git-scm.com/)
- [GitHub CLI (`gh`)](https://cli.github.com/) for GitHub-related skills

### Install

**Option A — Marketplace (recommended)**

Run these commands inside Claude Code:

```text
/plugin marketplace add argami/gtools
/plugin install gtools@gtools
```

**Option B — Try it for one session (no install)**

```bash
claude --plugin-url https://github.com/argami/gtools/archive/refs/heads/main.zip
```

**Option C — Local development**

```bash
claude --plugin-dir /path/to/gtools
```

**Verify:** Type `/gtools:` in Claude Code. Autocomplete should display the seven available skills.

## Configuration and dependencies

| Feature | Requirement |
|:--|:--|
| GitHub and PR skills | Authenticated `gh` CLI with appropriate repository permissions |
| Team orchestration | Claude Code Agent Teams enabled |
| Timesheets | BambooHR credentials saved to `~/.timesheets_config.json` after initial setup |
| TypeSafe integration | Optional `TYPESAFE_API_KEY` environment variable |
| Review hooks | Plugin installed and hooks enabled; `jq` available on `PATH` (the hooks only warn if it is missing) |
| `post-push-review` | A review app or workflow that reviews your PRs; see the variables below |

To enable Agent Teams for `team-lead`:

```bash
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
claude --teammate-mode auto
```

### Environment variables

| Variable | Default | Used by | Meaning |
|:--|:--|:--|:--|
| `GTOOLS_REVIEW_BOT` | `sandcastle` | `post-push-review` | Part of the GitHub login of the app that reviews your PRs (case-insensitive; apps appear as `name[bot]`) |
| `GTOOLS_REVIEW_WORKFLOW` | _(unset)_ | `post-push-review` | Set to a workflow name if your reviewer is a GitHub Actions workflow instead of an app |
| `TYPESAFE_API_KEY` | _(unset)_ | several skills | Enables the optional TypeSafe classifier (below) |
| `GTOOLS_RULES` | _(none)_ | session-start hook | Comma-separated rules to load into every session, or `all` (also asked when you enable the plugin) |

### Portable rules

`rules/*.md` are opt-in instructions injected at session start (nothing is loaded by default). Set `GTOOLS_RULES` or answer the `rules` prompt when enabling the plugin:

| Rule | Needs | What it does |
|:--|:--|:--|
| `plan-mode` | - | Ask one question at a time while planning; iterate to consensus |
| `language` | - | Reply in the user's language; generated artifacts always in English |
| `code-investigation` | `cymbal` | Use the symbol index before grep |
| `rtk` | `rtk` | Prefix shell commands with `rtk` |
| `acli-jira` | `acli` | Create and edit Jira tickets with ADF descriptions |

A rule whose tool is not installed is skipped with a notice. `bash scripts/setup.sh` checks the tools and offers to install missing ones (asks before each install). Add your own by dropping a `rules/<name>.md` with a `requires: <tool>` frontmatter line.

### Optional: TypeSafe

Selected skills can use [TypeSafe](https://typesafe.ai) for calibrated semantic decisions. It is **off by default**: without a key, Claude makes these judgments itself. With a key set, the text listed below is sent to `api.typesafe.ai`.

```bash
export TYPESAFE_API_KEY=your_key_here
```

| Skill | TypeSafe responsibility | Text sent to TypeSafe |
|:--|:--|:--|
| `update_timesheets` | Detect dry-run intent across phrasings and languages | Your request message |
| `squash-branch` | Classify commit-message conventions | The last 20 commit subjects |
| `squash-branch` | Interpret approval or rejection of the plan | Your reply |
| `team-lead` | Parse reviewer verdicts | The Reviewer's message |

**TypeSafe is optional:** every skill works the same way without it.

## Contributing

Contributions and new skills are welcome.

1. Create `skills/<category>/<skill-name>/` (`git`, `review`, `orchestration` or `productivity`; a new category folder must also be listed in `skills` in `plugin.json`).
2. Add a `SKILL.md` with frontmatter metadata and step-by-step instructions.
3. Add a detailed `README.md` for complex skills.
4. Update the version in `.claude-plugin/plugin.json` when publishing (it is the only place the version lives; `marketplace.json` omits it).
5. Test the skill via `/gtools:<skill-name>` in Claude Code, and run `bash tests/hooks.sh` if you touched the hooks.

See [AGENTS.md](AGENTS.md) for development conventions and skill structure.

## Support

Found an issue or have an idea? [Open a GitHub issue](https://github.com/argami/gtools/issues).

## License

Released under the **MIT License**.
