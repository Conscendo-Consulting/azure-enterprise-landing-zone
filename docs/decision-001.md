# 001 · Separate application subscriptions, one platform team

## Context

Claims and patient intake teams have different operators and release schedules. Each needs to inspect its own environment. Network egress, policy and activity logs have to be managed in one place without giving application teams write access to them.

## Decision

Give each application its own subscription and spoke network, with Reader for its team at resource group scope. Put connectivity, management and identity in three platform subscriptions. Assign policy at the applications management group so new resources inherit it after placement.

Assign policy in report-only mode by default. Each rule is enforced by its own reviewed change to `enforced_controls`, after an optional test in a subscription beside the applications group. Initiative rules take their effect as a parameter so one can block while the others report, and each assignment records the source revision. Each block message names the rule and the accepted values, so an engineer can correct a request without asking the platform team. Exemptions are scoped, time-limited and keep at least one baseline control.

Keep the single resource group sandbox as a separate root with separate state, for a first check in a subscription that already exists.

## Tradeoffs

Five subscriptions cost more to order and operate than resource groups in one. Report-only mode leaves prohibited changes possible until someone turns enforcement on. Policy changes are applied with Terraform by the platform team. This repository has no policy pipeline. The recorded revision is whatever the operator supplies, and nothing checks that a rule was tested before it was enforced. A rule edited in place reaches both the test subscription and the applications group at once, so try a changed rule in a separate test estate first.

[Overview](../README.md) · [Platform design](platform.md) · [Security controls](security.md)
