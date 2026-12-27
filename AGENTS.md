# Engineering guide

Read the scenario and operations guide before changing the baseline. Keep the request and migration checks independent of Azure. Run all README checks and include a failing case for every new input rule. Explain changes to privilege, policy scope, routing and teardown in the pull request. Keep state, plans, tenant identifiers and live acceptance evidence private. CI must never apply infrastructure.

## Dependabot

After a successful Terraform PR run, the default branch workflow checks the signed Dependabot commit and queues a squash merge only if every dependency is a patch or minor update. Required checks, CodeQL and branch currency still apply. Review major, unclassified, conflicting or multi-commit updates manually. Rebase stale PRs through Dependabot so it can regenerate its signed commit. To pause automation, disable the Dependabot auto-merge workflow and cancel any pending auto-merges.
