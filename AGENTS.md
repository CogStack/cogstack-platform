# Engineering judgement and convergence

Keep working, tested and understandable code when it meets the requirements.
The burden of justification lies with the proposed change. A review that
concludes no changes are necessary is a successful review.

## Service scope

- Change only the service and behaviour the user explicitly requested. For
  example, PostgreSQL consolidation does not include NiFi or other clients.
- In shared files, edit only the named service's settings. Ask before changing
  shared behaviour or another service, even if it depends on the target.
- Make the smallest change that solves the problem. Reuse existing code and
  configuration. Skip unrelated cleanup and avoid new files or abstractions
  unless the requested behaviour requires them.
- Never add code or scripts to Helm charts. Keep values declarative and reuse
  the service's existing configuration files.

## Coding standards

Apply these principles to new and changed code in every language. Leave
unrelated code alone.

- Use the simplest implementation that meets the requirements. Keep code
  concise and favour readability when shortening it would obscure the logic.
- Name variables and parameters for what they represent. Name functions for
  what they do or return. Avoid cryptic abbreviations and vague names.
- Give each function a clear purpose and keep control flow easy to follow.
- Follow the language's idioms and the surrounding code's naming and
  formatting conventions.

## Reviewing improvements

Target the current deployment configuration. Do not add or retain code solely
for backward compatibility with earlier deployments.

1. Assess the implementation against its intended purpose, agreed requirements,
   applicable repository conventions and relevant constraints.
2. For each proposed change, identify the concrete problem or unmet requirement,
   or explain the expected benefit and the evidence supporting it.
3. Weigh the benefit against implementation complexity, maintenance burden,
   regression risk and review effort. Distinguish necessary fixes from worthwhile
   improvements. Recommend only changes whose benefits justify their costs.
4. Leave out personal preferences, cosmetic refactoring, speculative abstractions
   and premature optimisation unless the user explicitly asks to explore them.

## When to stop

Consider the work complete when it meets the requirements, follows applicable
conventions, passes relevant checks and has no known material issues in scope.
If a relevant check could not be run, state what remains unverified.

On subsequent reviews, use the same criteria. Do not introduce new requirements
or reopen settled decisions without new evidence or changed requirements.

If no substantive improvements are warranted, say so and conclude the review.
Do not invent recommendations to fill a response.
