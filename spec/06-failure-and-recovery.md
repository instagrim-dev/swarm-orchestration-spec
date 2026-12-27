# Failure and Recovery

**Document version:** 1.1  
**Date:** 2026-05-24

## Purpose

When agents or the swarm fail or stop early, implementations need consistent expected behavior so the system can recover and humans can inspect or re-seed. This document defines requirements for abandoned claims, stuck swarm, and partial success.

## Abandoned claims

An agent may die or hang while holding a claim (see [03-true-full-swarm](03-true-full-swarm.md): world model `Claims`, agent loop `Acquire(..., TTL)`).

**Requirement:** Claims MUST be **mortal** — they expire automatically when their TTL elapses. This ensures abandoned claims do not block work indefinitely without requiring heartbeat or lease renewal protocols.

When using the [Agent Coordination Substrate](https://github.com/instagrim-dev/agent-coordination-substrate) enforcement layer, this property is guaranteed by the claim mortality invariant: all claims have a finite `expires_at_unix` and the `ClaimStore` reaps them on expiry. Remote claims (from agents on other hosts) MUST have `ttl_seconds > 0` at acquire time.

Implementations not using the substrate MUST provide equivalent mortality semantics — either TTL-based expiry or a heartbeat/lease protocol with documented timeout behavior.

## Stuck swarm

The swarm may make no progress for a defined period (e.g. no deposits, no goal advancement). Expected responses:

- **Monitor** (if present): Reshape the genome to inject a coordinator or change strategy (see [02-adaptive-meta-orchestrator](02-adaptive-meta-orchestrator.md)).
- **Human control:** Pause, nudge (deposit signals), or change goal/scope/constraints (see [04-human-interface](04-human-interface.md) control points).
- **Signal-based detection:** When using zone pressure from the substrate advisory layer, a zone in state `quiet` (zero live signals) with no active claims indicates convergence or stuckness depending on goal satisfaction.

Implementations should detect stuckness (e.g. via Quiet threshold, zone pressure, or progress metrics from [03-true-full-swarm](03-true-full-swarm.md)) and either trigger Monitor logic or surface the state to the human for override.

## Partial success

The swarm may stop with some work done and some not (e.g. timeout, human stop, or GoalSatisfied only partially met). To support accept/reject or re-seed:

- Represent the outcome as **environment snapshot + goal status**: e.g. current RepoSnapshot (or diff), signal map state (or zone pressure summary), active claims, and whether GoalSatisfied(goal) holds or which predicate failed.
- The human can then accept (keep state), reject (revert or discard), or re-seed (change goal/scope and restart). See [04-human-interface](04-human-interface.md) "Accept / reject outcome."

When using the substrate, the zone pressure readout (`Readout(zone)` → `ZonePressure{State, Score, Trend, Signals}`) provides a structured snapshot of environment state suitable for outcome representation.

No prescribed format is given; the requirement is that implementations provide enough information (snapshot + goal status) for the human to decide.

## Operator override of claims

When a swarm is stuck due to a held claim (agent unresponsive but claim not yet expired), operators SHOULD have the ability to override the claim. When using the substrate enforcement layer, this is the `Override(zone, operator_id, reason)` operation — all enforcement primitives are overridable by an authorized operator. The spec does not mandate a specific override UI; the capability must exist.

## Optional profile: Verified Continuity

This profile is additive and does not change the [v1.1 conformance minimum](07-conformance.md). It applies when an orchestrator claims it can continue an existing objective across worker loss, with independently verifiable outcomes. It does not prescribe a scheduler, storage engine, receipt format, or trust mechanism.

### Work ownership is not effect authority

After a claim expires, is released, or is overridden, a successor may claim the work under the applicable coordination policy. Claim acquisition alone says nothing about whether the predecessor's external effect was dispatched or completed, or whether another attempt is authorized. The effect owner, not the signal map or claim store, resolves that question.

### Observable behavior

| Boundary | Required for this optional profile |
|----------|------------------------------------|
| Continue the same objective | Bind recovery to the original objective and revision, permitted scope, verification contract, reconciled completed effects, unresolved outcomes, and remaining allowance. Historical authority is not a new grant. Revalidate live authority at the next consequential action; do not refill allowance or silently change the objective on restart. |
| Reconcile before acting | Distinguish work not dispatched, a known outcome, and an unresolved outcome. Preserve and reuse a known result only within its valid scope. For an unresolved effect, hold the affected action until an authoritative readback or explicitly authorized recovery path resolves whether and how it can proceed. Do not blindly retry or count unknown spend as zero. |
| Make steering observable | Record guidance as received separately from its first effective action. Bind the latter to the action or record that none occurred. Guidance may change strategy within the current objective; a change of objective or authority requires explicit revision or authorization. |
| Distinguish stopping from completion | A quiet environment, exhausted allowance, operator stop, or privately passing candidate is not original acceptance. A completed outcome requires an independent check of the actual authorized result against the original contract and an authoritative settlement record. Report a hold, refusal, or bounded residual as such. |
| Support read-only verification | An isolated reader with the required evidence and separately established trust inputs can distinguish original acceptance, settlement, and effect order from partial or stale evidence. Reading history does not confer authority to re-execute. |

### Qualification examples

- Kill and reap a worker after a durable effect. A cold successor resumes the original objective and remaining allowance, reconciles the predecessor's effect without repeating it, and obtains independent acceptance and settlement of the actual result.
- Crash between possible external dispatch and local acknowledgment. The replacement claim is available, but the affected action remains on hold until authoritative reconciliation. A missing or foreign receipt cannot establish acceptance or justify retry.
- Lose the worker after receiving guidance but before it affects an action. Cold readback shows received, not effective. If guidance later takes effect, bind it to the first authorized affected action. A quiet run with no independently accepted result does not become completed.

### Non-normative implementation witnesses

BMO records bounded examples of [cold same-objective recovery and settlement](https://github.com/instagrim-dev/bmo/issues/3016#issuecomment-7668040376), [received versus effective steering](https://github.com/instagrim-dev/bmo/issues/3018#issuecomment-7669091249), and [detached historical verification on the installed Linux ARM64 signed-successor path](https://github.com/instagrim-dev/bmo/issues/3121#issuecomment-7672258680). These examples illustrate individual boundaries. They do not establish blanket spec conformance, universal portability, a fairness guarantee, or a transfer of live authority.
