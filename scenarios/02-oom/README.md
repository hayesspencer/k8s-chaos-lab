# 02-oom — OOMKilled

A container that allocates more memory than its limit allows.

## Symptom

```
$ kubectl -n chaos-lab describe pod -l app=chaos-app | grep -A4 'Last State'
    Last State:     Terminated
      Reason:       OOMKilled
      Exit Code:    137
```

Exit code **137** = `128 + SIGKILL(9)`. The cgroup OOM killer ran.

## Diagnose

```bash
kubectl -n chaos-lab describe pod -l app=chaos-app
kubectl -n chaos-lab top pod -l app=chaos-app   # requires metrics-server
```

The describe output shows:
- `Last State: Terminated, Reason: OOMKilled, Exit Code: 137`
- Restart count climbing
- Events: `BackOff: Back-off restarting failed container`

## Fix — two options, depending on root cause

```bash
# Option A: app legitimately needs more memory — raise the limit.
kubectl -n chaos-lab patch deployment chaos-app --type=json -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/resources/limits/memory","value":"512Mi"}
]'

# Option B: app has a memory leak — fix the app.
./bin/chaos.sh heal   # restores base state; removes the leak injection
```

## Interview talking points

- **Why `OOMKilled` and not `CrashLoopBackOff`?** Both can happen, but `OOMKilled` is specifically about exceeding cgroup memory limits. CrashLoopBackOff is a *state* (back-off between restarts); OOMKilled is the *reason for the last termination*. A pod can simultaneously be in CrashLoopBackOff state with OOMKilled reason.
- **Exit code 137?** SIGKILL (9) + 128 base = 137. Always the cgroup OOM killer when paired with `Reason: OOMKilled`.
- **`requests` vs `limits`?** Memory requests reserve capacity on a node (scheduling). Memory limits are hard caps — exceeding triggers OOM. If you set limits = requests, your pod is "Guaranteed" QoS and won't be evicted under node pressure.
- **The senior move:** an OOMKill on launch (with leak intentionally injected) is rare in real life — usually it's a memory leak under load. Look at `top pod` over time, then check histograms of resident size before raising limits as a knee-jerk reaction.
