# 01-crashloop — CrashLoopBackOff

A container that exits immediately on every start.

## Symptom

```
$ kubectl -n chaos-lab get pods
NAME                         READY   STATUS             RESTARTS   AGE
chaos-app-7c4f9c8d6-x4lkw    0/1     CrashLoopBackOff   3          50s
chaos-app-7c4f9c8d6-zr8nb    0/1     CrashLoopBackOff   3          50s
```

Back-off intervals grow exponentially: 10s, 20s, 40s, 80s, capped at 5m. **The pod itself never reaches a healthy state** — kubelet keeps restarting it.

## Diagnose

The current container is dead, so `kubectl logs` against it is empty. The crash reason lives in the **previously-terminated** container — fetch with `--previous`:

```bash
POD=$(kubectl -n chaos-lab get pod -l app=chaos-app -o jsonpath='{.items[0].metadata.name}')

kubectl -n chaos-lab describe pod "$POD" | grep -A5 "Last State"
kubectl -n chaos-lab logs "$POD" --previous
```

In one shot, use the bundle script — it walks every CrashLoopBackOff pod and packages describe + current + previous logs:

```bash
./bin/crashloop-bundle.sh
```

## Fix

```bash
./bin/chaos.sh heal
```

Re-applies the base deployment (removing the bad env var) and waits for the rollout.

## Interview talking points

- **Why `--previous`?** Logs are per-container-process. When kubelet restarts the container, the new instance starts with empty logs. The previous instance's logs are kept until the *next* restart — they have the crash reason.
- **Why exponential back-off?** Stops a tight crash loop from saturating kubelet, the apiserver, and the image registry. Sleeps grow 10s → 20s → 40s → 80s → … capped at 300s.
- **What's the senior move?** Two strikes before alerting. A single restart is often a flaky deploy; a `CrashLoopBackOff` that's been firing for 5+ minutes is a real incident. Alert rules should use `for: 5m` on this signal.
