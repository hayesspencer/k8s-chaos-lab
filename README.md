# k8s-chaos-lab

[![CI](https://github.com/hayesspencer/k8s-chaos-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/hayesspencer/k8s-chaos-lab/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A one-command Kubernetes lab for practicing real failure modes — `CrashLoopBackOff`, `OOMKilled`, `ImagePullBackOff`, `Pending`, stalled rollouts, broken service selectors — on a local kind cluster, with each scenario documented as an incident report (symptom → kubectl evidence → fix → talking points).

This is the kind of debugging that comes up in every SRE / platform / DevOps interview, but written down once instead of repeated from memory.

## Quick start

```bash
./bin/up.sh                              # create kind cluster, build + load image, apply base
./bin/chaos.sh                           # show the menu of scenarios
./bin/chaos.sh 01-crashloop              # inject a scenario
kubectl -n chaos-lab get pods -w         # watch the carnage
./bin/crashloop-bundle.sh                # one-shot evidence collector
./bin/chaos.sh heal                      # restore base state
./bin/down.sh                            # tear it all down
```

Requires `docker`, `kind`, and `kubectl` on `PATH`.

## Scenarios

| # | Scenario | Failure mode | Recovery |
|---|---|---|---|
| 1 | [01-crashloop](scenarios/01-crashloop/) | `CrashLoopBackOff` — container exits on startup | `heal` |
| 2 | [02-oom](scenarios/02-oom/) | `OOMKilled` — exceeds cgroup memory limit | raise limit or fix leak |
| 3 | [03-image-pull](scenarios/03-image-pull/) | `ErrImagePull` / `ImagePullBackOff` — bad image tag | fix tag / pull secret |
| 4 | [04-pending](scenarios/04-pending/) | `Pending` — resource request exceeds node capacity | right-size or add capacity |
| 5 | [05-bad-rollout](scenarios/05-bad-rollout/) | new revision never becomes Ready; rollout stalls | `kubectl rollout undo` |
| 6 | [06-service-mismatch](scenarios/06-service-mismatch/) | pods running, Service has zero endpoints | align selector with labels |

Each scenario directory has a `break.sh` and a `README.md` walking through the diagnose-and-fix flow.

## The evidence collector

[`bin/crashloop-bundle.sh`](bin/crashloop-bundle.sh) — for every pod in `CrashLoopBackOff` in a namespace, collects:

- `describe.txt` — events + container statuses
- `current.log` — last 500 lines from the live container
- **`previous.log` — last 500 lines from the *previously terminated* container** (the actual crash)
- `pod.yaml` — the full pod spec

…and packages them into a single `tar.gz`. Exits non-zero if anything is crashlooping, so it fits into an alerting pipeline.

```bash
NAMESPACE=chaos-lab ./bin/crashloop-bundle.sh
# → /tmp/crashloop-bundle-20260527T173002.tar.gz
```

The `--previous` logs are the bit most engineers forget about. When kubelet restarts a crashed container, the new process starts with empty logs; the crash reason is in the *previous* container's stream.

## Why this repo exists

Most "k8s tutorial" repos show happy-path deploys. SRE and platform interviews don't ask about those — they ask:

> *"A pod is in CrashLoopBackOff. How do you debug it?"*
> *"How do you tell if a Pending pod is unschedulable vs waiting for an image?"*
> *"What's the difference between liveness and readiness when a rollout stalls?"*
> *"Pods are healthy but traffic isn't reaching them. Where do you look?"*

Each scenario in this repo is a hands-on answer to one of those questions, with the exact `kubectl` invocations and a written explanation of the gotchas (multi-arch image pulls, `--previous` logs, three-way-merge surprises, scheduler vs. runtime resource semantics, etc.).

## Project layout

```
.
├── app/
│   ├── chaos_app.py        # 60-line stdlib HTTP server with env-driven failure modes
│   └── Dockerfile
├── k8s/base/
│   ├── kind-config.yaml    # single-node cluster
│   ├── namespace.yaml
│   ├── deployment.yaml     # liveness + readiness probes, resource limits, maxUnavailable: 0
│   └── service.yaml
├── scenarios/
│   ├── 01-crashloop/{break.sh, README.md}
│   ├── 02-oom/{break.sh, README.md}
│   ├── 03-image-pull/{break.sh, README.md}
│   ├── 04-pending/{break.sh, README.md}
│   ├── 05-bad-rollout/{break.sh, README.md}
│   └── 06-service-mismatch/{break.sh, README.md}
└── bin/
    ├── up.sh                  # create cluster, build + load image, apply manifests
    ├── down.sh                # delete cluster (confirmation required unless FORCE=1)
    ├── chaos.sh               # dispatcher: chaos.sh <scenario> | chaos.sh heal
    └── crashloop-bundle.sh    # evidence collector for CrashLoopBackOff pods
```

## How `chaos.sh heal` works

It deletes the deployment and re-applies the base manifest, then waits for the rollout. The reason for delete+apply (rather than `kubectl apply` alone): scenarios use `kubectl patch --type=json` to inject env vars and broken images. Those patches end up in the live spec but *not* in the `last-applied-configuration` annotation, so a vanilla `apply` of the base manifest doesn't always strip them via three-way merge. Delete + recreate is deterministic.

## Teardown

```bash
./bin/down.sh             # prompts for confirmation
FORCE=1 ./bin/down.sh     # skip the prompt (use in CI)
```

## License

MIT
