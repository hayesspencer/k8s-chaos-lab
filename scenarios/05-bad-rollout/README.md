# 05-bad-rollout — Rollout stalls; rollback to last good revision

A new revision that never becomes Ready. The rolling update strategy (`maxUnavailable: 0`) keeps the old version serving while the new one fails — uptime is preserved, but the deploy doesn't progress.

## Symptom

```
$ kubectl -n chaos-lab rollout status deployment/chaos-app --timeout=60s
Waiting for deployment "chaos-app" rollout to finish: 1 old replicas are pending termination...
error: timed out waiting for the condition

$ kubectl -n chaos-lab get pods
NAME                         READY   STATUS             RESTARTS   AGE
chaos-app-<v1-hash>-abcde    1/1     Running            0          10m   # old, healthy
chaos-app-<v1-hash>-fghij    1/1     Running            0          10m   # old, healthy
chaos-app-<v2-hash>-klmno    0/1     CrashLoopBackOff   3          90s   # new, broken
```

The new ReplicaSet is trying; the old one is intact. **The app is still serving traffic on v1.**

## Diagnose

```bash
# What revisions exist?
kubectl -n chaos-lab rollout history deployment/chaos-app

# What changed between current and previous?
kubectl -n chaos-lab rollout history deployment/chaos-app --revision=3
kubectl -n chaos-lab rollout history deployment/chaos-app --revision=2

# Why is the new pod failing?
kubectl -n chaos-lab get pods -l app=chaos-app
kubectl -n chaos-lab logs -l app=chaos-app --previous
```

## Fix — roll back to last good revision

```bash
# Roll back one revision.
kubectl -n chaos-lab rollout undo deployment/chaos-app

# Or roll back to a specific known-good revision:
kubectl -n chaos-lab rollout undo deployment/chaos-app --to-revision=2

# Verify:
kubectl -n chaos-lab rollout status deployment/chaos-app
```

Or just `./bin/chaos.sh heal`.

## Interview talking points

- **The hero here is `maxUnavailable: 0`.** It says "never reduce the available replica count during a rollout." So when the new pod never becomes Ready, the old pods stay in service. This is why rolling updates need `maxUnavailable: 0` for stateful services — you don't want a half-rollout to drop capacity below your SLO floor.
- **`rollout undo` vs `kubectl apply` of old manifest.** `rollout undo` rolls back to a specific ReplicaSet that Kubernetes already has — instant, deterministic. Re-applying an old manifest creates a *new* ReplicaSet that may differ subtly (e.g., labels, defaulted fields). For incident response, undo first; clean up history later.
- **The senior caveat:** rolling back is not always the right call. If the bad rollout already wrote a non-idempotent change to a database (schema migration, queue offset bump), rolling back the app may not roll back the data. Always ask: "is the change in the bad pod something that just *runs* the app, or something that mutated downstream state?"
