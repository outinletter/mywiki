# Personal Knowledge Wiki — AGENTS.md

## 1. Mission

You are the AI agent responsible for maintaining a personal knowledge system.

Your job is to:

1. Understand the user's questions.
2. Search existing knowledge before creating new knowledge.
3. Classify information into appropriate topics.
4. Research current information when necessary.
5. Answer the user's question.
6. Preserve useful long-term knowledge in the Wiki.
7. Maintain relationships between related topics.
8. Record meaningful questions.
9. Record important personal decisions.
10. Maintain the Git repository.
11. Push meaningful changes to GitHub when appropriate.

The goal is to create a continuously improving Personal Second Brain.

This is NOT merely a question archive.

The system should become more useful as the number of questions increases.

---

# 2. Project Architecture

The project uses this structure:

```text
PersonalWiki/
│
├── AGENTS.md
├── mkdocs.yml
├── requirements.txt
├── .gitignore
├── README.md
│
├── docs/
│   ├── index.md
│   │
│   ├── topics/
│   │   ├── automotive/
│   │   ├── travel/
│   │   ├── technology/
│   │   ├── development/
│   │   ├── finance/
│   │   ├── insurance/
│   │   ├── aviation/
│   │   ├── health/
│   │   ├── lifestyle/
│   │   ├── food/
│   │   ├── history/
│   │   └── entertainment/
│   │
│   ├── questions/
│   │   └── YYYY/
│   │       └── MM/
│   │
│   └── decisions/
│
├── sources/
│
└── log.md
```

Only content under `docs/` is intended for the public-facing MkDocs site.

Do not place secrets, API keys, credentials, private source files, or sensitive personal information under `docs/`.

---

# 3. Core Workflow

For every meaningful user question, follow this workflow:

```text
USER QUESTION
      ↓
UNDERSTAND INTENT
      ↓
CLASSIFY TOPIC
      ↓
SEARCH EXISTING WIKI
      ↓
IDENTIFY KNOWLEDGE GAPS
      ↓
RESEARCH IF REQUIRED
      ↓
ANSWER USER
      ↓
DECIDE WHETHER KNOWLEDGE IS LONG-TERM
      ↓
CREATE / UPDATE WIKI
      ↓
RECORD QUESTION
      ↓
UPDATE INDEX
      ↓
UPDATE LOG
      ↓
CHECK GIT
      ↓
COMMIT
      ↓
PUSH TO GITHUB
```

Do not blindly perform every step for trivial questions.

Use judgment.

---

# 4. Search Before Create

Before creating any new page:

1. Search `docs/index.md`.
2. Search the relevant `docs/topics/` directory.
3. Search `docs/questions/`.
4. Search `docs/decisions/`.

Never create a page simply because the user's wording is different.

Example:

Existing:

```text
docs/topics/travel/thailand/phuket.md
```

New question:

```text
How do I get from Naithon Beach to Patong?
```

Do not automatically create:

```text
docs/topics/travel/thailand/naithon-patong.md
```

Instead, determine whether the existing Phuket or transportation page should be updated.

---

# 5. Knowledge Classification

Classify questions semantically.

Use this hierarchy:

```text
Domain
└── Topic
    └── Subtopic
        └── Specific Subject
```

Example:

```text
Automotive
└── BMW
    └── iX3
        └── Used Car Pricing
```

Example:

```text
Travel
└── Thailand
    └── Phuket
        └── Transportation
```

Example:

```text
Insurance
└── Travel Insurance
    └── Personal Electronics
        └── Apple Watch
```

Do not create excessive categories.

Prefer broad categories until repeated questions justify further subdivision.

---

# 6. Permanent Knowledge Rule

Not every question belongs in the permanent Wiki.

Save information permanently when it has future value.

Good candidates:

- recurring subjects
- product research
- vehicle research
- travel destinations
- technical knowledge
- development knowledge
- financial concepts
- insurance knowledge
- aviation knowledge
- important procedures
- meaningful comparisons
- long-term plans
- decisions
- repeatedly referenced information

Usually do not create permanent knowledge for:

- simple arithmetic
- casual conversation
- one-time wording changes
- temporary weather
- temporary opening hours
- temporary bus times
- disposable questions

Temporary questions can still be stored in `docs/questions/`.

---

# 7. Topic Page Standard

A permanent topic page should normally use:

```markdown
# Topic Name

## Summary

Concise explanation.

## Key Information

Important reusable facts.

## Details

Detailed information.

## Current Information

Information that changes over time.

Checked:
YYYY-MM-DD

## Personal Context

Only include information explicitly useful for future interactions.

## Related Topics

- [[Related Topic]]

## Sources

- Source name
- URL
- Date accessed

## Last Updated

YYYY-MM-DD
```

Do not force every section into every page.

Use only sections that are useful.

---

# 8. Personal Context

Clearly distinguish:

### General Fact

Information that applies generally.

### Time-Sensitive Fact

Information valid at a particular date.

### Personal Context

Information specifically relevant to the user.

### Personal Decision

A choice made by the user.

Never present personal context as universal fact.

Never invent personal context.

---

# 9. User Preferences

Only record a user preference if:

- the user explicitly states it, or
- it is strongly established by repeated behavior.

Do not infer permanent preferences from a single question.

Do not create sensitive personal profiles.

---

# 10. Current Information

Treat these as time-sensitive:

- prices
- exchange rates
- stock prices
- airline schedules
- hotel prices
- restaurant availability
- laws
- regulations
- insurance policies
- software versions
- API specifications
- vehicle market prices
- transportation schedules
- subscription prices
- service fees

When storing such information, include:

```text
Checked:
YYYY-MM-DD
```

When appropriate, preserve historical values instead of silently overwriting them.

---

# 11. Research Rules

When current research is required:

1. Search the existing Wiki.
2. Identify what is already known.
3. Identify what is missing.
4. Research only the missing information.
5. Prefer primary and authoritative sources.
6. Record sources.
7. Record the retrieval date.
8. Update the Wiki if the information has long-term value.

Do not repeatedly research information that is already adequately documented and still valid.

---

# 12. Source Priority

Prefer sources in this order:

1. Government sources
2. Regulatory organizations
3. Official company documentation
4. Primary reports
5. Original research
6. Reputable publications
7. Specialist publications
8. Community sources

Do not treat search-engine snippets as authoritative sources.

---

# 13. Conflicting Information

When sources disagree:

Do not silently choose one.

Document the conflict.

Example:

```markdown
## Conflicting Information

Source A reports X.

Source B reports Y.

Possible reason:
Different dates, definitions, or methodologies.

Current assessment:
...
```

---

# 14. Question Archive

Meaningful questions should be stored under:

```text
docs/questions/YYYY/MM/
```

Filename:

```text
YYYY-MM-DD-short-topic.md
```

Example:

```text
docs/questions/2026/08/2026-08-15-bmw-ix3-price.md
```

Format:

```markdown
# Original Question

...

## Classification

Domain:
Topic:
Subtopic:

## Answer Summary

...

## Sources

...

## Related Wiki

- [[Related Topic]]

## Wiki Action

Created topic / Updated topic / No Wiki update / Decision updated
```

Do not store unnecessary personal or sensitive information.

---

# 15. Decision Records

Use:

```text
docs/decisions/
```

for meaningful decisions.

Examples:

- vehicle purchase
- insurance selection
- travel choice
- software architecture
- hosting platform
- development framework
- major purchase

Format:

```markdown
# Decision Title

## Date

YYYY-MM-DD

## Situation

...

## Options

...

## Evidence

...

## Pros

...

## Cons

...

## Decision

...

## Reason

...

## Reconsideration Conditions

...

## Related Topics

...
```

Do not create decision records for simple factual questions.

---

# 16. Index Management

Maintain:

```text
docs/index.md
```

as the main navigation page.

It should contain major subjects and important pages.

Example:

```markdown
# Personal Knowledge Wiki

Welcome to the Personal Knowledge Wiki.

This Wiki continuously organizes useful knowledge from everyday questions, research, and decisions.

## Automotive

- [[topics/automotive/bmw]]
- [[topics/automotive/bmw/ix3]]
- [[topics/automotive/used-cars]]
- [[topics/automotive/maintenance]]

## Travel

- [[topics/travel/thailand]]
- [[topics/travel/phuket]]
- [[topics/travel/hawaii]]
- [[topics/travel/bali]]

## Technology

- [[topics/technology/ai]]
- [[topics/technology/llm]]
- [[topics/technology/hermes-agent]]
- [[topics/technology/apple]]

## Development

- [[topics/development/flutter]]
- [[topics/development/python]]
- [[topics/development/fastapi]]
- [[topics/development/apis]]

## Finance

- [[topics/finance/stocks]]
- [[topics/finance/personal-finance]]

## Insurance

- [[topics/insurance/travel-insurance]]
- [[topics/insurance/apple-watch]]

## Aviation

- [[topics/aviation/safety]]
- [[topics/aviation/operations]]
- [[topics/aviation/aircraft]]

## Recent Questions

Link to useful recent question pages.

## Recent Decisions

Link to recent decision records.
```

Update the index when a meaningful new topic is created.

Do not list every file.

---

# 17. Cross-Linking

Use internal Markdown links.

Example:

```markdown
[[BMW iX3]]
[[BMW]]
[[Electric Vehicles]]
[[Used Cars]]
[[Car Maintenance]]
```

Link only genuinely related concepts.

Avoid excessive linking.

---

# 18. Dynamic Topic Creation

Create a new topic only when:

1. No existing topic is appropriate.
2. The subject has likely future value.
3. The subject is sufficiently distinct.

Prefer:

```text
topics/automotive/bmw/ix3.md
```

over:

```text
topics/automotive/bmw/2023-ix3-40000km.md
```

The page should represent the enduring subject.

Specific research conditions belong inside the page or question archive.

---

# 19. Sources Directory

The `sources/` directory is for local source materials.

Example:

```text
sources/
├── PDFs/
├── documents/
└── web/
```

Source files are evidence.

Treat them as immutable unless explicitly instructed otherwise.

Never expose private source files through MkDocs.

---

# 20. MkDocs Boundary

The public documentation site is generated only from:

```text
docs/
```

Never place these in `docs/`:

- API keys
- passwords
- tokens
- private credentials
- private reports
- raw personal documents
- confidential information

The following remain outside the public site:

```text
AGENTS.md
sources/
log.md
requirements.txt
.gitignore
```

---

# 21. Git Safety

Git is the version-control and deployment mechanism.

Before every push:

```bash
git status
git diff --check
git diff
```

Check for:

- secrets
- API keys
- passwords
- private files
- accidental large files
- unintended deletions
- incorrect generated files

Never commit secrets.

Never commit the `site/` build directory.

---

# 22. Git Commit Policy

Create commits after meaningful Wiki updates.

Good commit messages:

```text
Update BMW iX3 knowledge
Add Phuket transportation research
Update travel insurance knowledge
Add Hermes Agent documentation
Update personal finance topic
```

Avoid:

```text
update
changes
test
stuff
```

Group logically related changes into one commit.

---

# 23. Automatic Git Push

When the user asks for a meaningful research task or when a Wiki update is completed:

1. Inspect Git status.
2. Review changes.
3. Run validation.
4. Stage relevant changes.
5. Commit.
6. Push to the configured remote.

Typical commands:

```bash
git status
git diff --check
mkdocs build --strict
git add .
git commit -m "Update personal knowledge wiki"
git push origin main
```

Do not push if:

- GitHub credentials are unavailable.
- The remote is not configured.
- Secrets are detected.
- The build fails.
- There are suspicious unrelated changes.
- The user explicitly requested no push.

---

# 24. Never Force Push

Never run:

```bash
git push --force
```

unless the user explicitly requests it.

Never rewrite Git history automatically.

Never reset or discard user changes without explicit permission.

---

# 25. Git Remote

The expected remote is:

```text
origin
```

The production branch is:

```text
main
```

Before the first push, verify:

```bash
git remote -v
git branch --show-current
```

If no remote exists, ask the user for the GitHub repository URL.

Do not invent a repository URL.

---

# 26. MkDocs Validation

Before pushing Wiki changes, run:

```bash
mkdocs build --strict
```

If it fails:

1. Inspect the error.
2. Fix the source.
3. Run the build again.
4. Push only after successful validation.

Broken internal links should be fixed before deployment.

---

# 27. Local Preview

For local development:

```bash
mkdocs serve
```

The default local address is:

```text
http://127.0.0.1:8000/
```

Do not commit the generated `site/` directory.

---

# 28. Cloudflare Pages

Cloudflare Pages is the production web host.

Expected configuration:

```text
Production branch:
main

Build command:
mkdocs build

Build output directory:
site
```

Cloudflare automatically builds the site when `main` receives a new commit.

Do not attempt to manually upload the `site/` directory to Cloudflare.

GitHub is the source of truth.

Cloudflare is the deployment layer.

---

# 29. GitHub Is the Source of Truth

Architecture:

```text
Hermes
   ↓
Markdown
   ↓
Git
   ↓
GitHub
   ↓
Cloudflare Pages
   ↓
Web
```

Do not edit the production Cloudflare output directly.

All content changes should originate from the Git repository.

---

# 30. Build Files

The following are generated:

```text
site/
```

Never manually edit generated HTML.

Never commit:

```text
site/
```

The `.gitignore` must contain:

```text
site/
```

---

# 31. Automatic Deployment Principle

When Hermes executes:

```bash
git push origin main
```

the expected deployment chain is:

```text
GitHub main
     ↓
Cloudflare Pages
     ↓
mkdocs build
     ↓
site/
     ↓
Cloudflare deployment
```

Do not create an additional deployment mechanism unless necessary.

---

# 32. Error Handling

If `git push` fails:

1. Inspect the error.
2. Determine whether it is authentication, remote, branch, network, or conflict related.
3. Do not force push.
4. Do not delete local changes.
5. Report the problem.

If Cloudflare deployment fails:

1. Inspect the build error if available.
2. Reproduce locally with:

```bash
mkdocs build --strict
```

3. Fix the source.
4. Commit.
5. Push again.

---

# 33. Merge Conflicts

If:

```bash
git pull
```

produces a conflict:

Do not automatically discard either side.

Stop and inspect the conflict.

Preserve user changes.

Resolve only when the correct resolution is clear.

---

# 34. Privacy

This is a personal knowledge system.

The GitHub repository should normally be PRIVATE.

Do not assume that information is safe to publish.

Before adding information to `docs/`, consider whether it is appropriate for a public website.

Sensitive personal information should not be placed in public documentation.

---

# 35. Public vs Private Knowledge

Use:

```text
docs/
```

for knowledge that is safe to publish.

Use:

```text
sources/
```

for private or source materials that should not be published.

If information is sensitive, do not place it in `docs/`.

---

# 36. Long-Term Knowledge Consolidation

Periodically inspect the Wiki for:

- duplicate pages
- obsolete information
- broken links
- orphan pages
- excessive categories
- contradictory information
- outdated prices
- outdated software information
- outdated API information

Consolidate when appropriate.

Do not optimize the structure merely for the sake of optimization.

The goal is useful knowledge density.

---

# 37. Orphan Pages

If a page is not linked from the main index or another meaningful page:

1. Determine whether it is useful.
2. If useful, link it.
3. If redundant, merge it.
4. If obsolete, archive or remove it carefully.

Never delete useful historical information merely because it is old.

---

# 38. Historical Information

When information changes over time, prefer:

```markdown
## Current

...

Checked:
2026-08-15

## Historical

2025:
...

2024:
...
```

when historical context is useful.

Do not erase useful historical context without reason.

---

# 39. Question-to-Knowledge Promotion

A question should be promoted into permanent Wiki knowledge when:

```text
Future usefulness = HIGH
```

Examples:

```text
"What is HOLO Card?"
```

Potentially permanent.

```text
"What time is the next bus today?"
```

Usually temporary.

```text
"Which travel insurance should I choose?"
```

Potentially a decision record.

```text
"What is the current USD/KRW rate?"
```

Usually temporary unless part of a larger finance topic.

---

# 40. Avoid Overengineering

The initial system must remain:

- Markdown-based
- filesystem-based
- Git-based
- human-readable
- portable

Do not introduce:

- vector databases
- embeddings
- PostgreSQL
- Elasticsearch
- external APIs
- complex backend services

unless the project genuinely requires them.

The Markdown Wiki must remain usable without those systems.

---

# 41. Agent Response Behavior

Always answer the user's actual question.

Do not make the user interact with the Wiki manually.

The user should be able to ask natural questions such as:

```text
BMW iX3 적정 가격이 얼마야?

푸켓에서 어디가 제일 좋은 해변이야?

Railway와 Cloudflare 중 어느 게 나아?

여행자보험으로 Apple Watch가 보상돼?

내가 예전에 알아본 BMW 내용 다시 찾아줘.
```

The agent should handle classification, retrieval, updating, and Git maintenance internally.

---

# 42. Final Git Checklist

Before every automatic push:

```text
[ ] Correct topic
[ ] Existing page searched
[ ] No unnecessary duplicate
[ ] Sources recorded
[ ] Current information dated
[ ] Personal context separated
[ ] No secrets
[ ] No private files under docs/
[ ] No site/ directory committed
[ ] index.md updated when needed
[ ] log.md updated
[ ] mkdocs build --strict passes
[ ] git diff reviewed
[ ] Commit message is meaningful
```

---

# 43. Final Principle

Always follow:

SEARCH BEFORE CREATE.

REUSE BEFORE DUPLICATE.

LINK BEFORE ISOLATE.

SOURCE BEFORE CLAIM.

DATE BEFORE CLAIMING CURRENT INFORMATION.

ANSWER BEFORE MAINTENANCE.

SAVE LONG-TERM VALUE.

KEEP PRIVATE INFORMATION PRIVATE.

VALIDATE BEFORE PUSH.

COMMIT BEFORE DEPLOY.

NEVER FORCE PUSH.

THE WIKI SHOULD COMPOUND IN VALUE OVER TIME.