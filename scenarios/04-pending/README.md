# 04-pending — Pods stuck Pending (Unschedulable)

A pod whose resource requests exceed what any node can offer.

## Symptom

```
$ kubectl -n chaos-lab get pods
NAME                         READY   STATUS    RESTARTS   AGE
chaos-app-58bcd9f7b6-c9ftv   0/1     Pending   0          45s
```

Pod is stuck in **Pending** — never assigned to a node. (Distinct from `ContainerCreating`, which means scheduling succeeded but the kubelet is still pulling the image / mounting volumes.)

## Diagnose

The scheduler explains itself in the Events section:

```bash
kubectl -n chaos-lab describe pod -l app=chaos-app | grep -A5 Events
```

Look for:

```
Warning  FailedScheduling  ...  0/1 nodes are available: 1 Insufficient cpu.
```

Other common Pending reasons in real clusters:
- `Insufficient memory` — symmetric to CPU.
- `node(s) had untolerated taint` — typical for control-plane nodes; need a toleration.
- `node(s) didn't match Pod's node affinity/selector` — labels mismatch.
- `pod has unbound immediate PersistentVolumeClaims` — PVC didn't bind, often a `StorageClass` issue.

## Fix

```bash
./bin/chaos.sh heal
```

In a real cluster you'd either:
1. **Right-size requests** — most often the offender is a copy-paste request value bigger than needed.
2. **Add capacity** — scale up the node pool / cluster autoscaler.
3. **Loosen affinity/taints** — if scheduling intent is wrong.

## Interview talking points

- **`requests` is for scheduling, `limits` is for runtime.** The scheduler only ever looks at `requests` when deciding where a pod can fit. If you have many small pods over-requesting CPU, you fragment node capacity and end up with Pending pods even though the cluster has spare cycles. This is one of the top causes of "the cluster is full" complaints.
- **Cluster autoscaler:** if you're on EKS/GKE with autoscaler enabled, an unschedulable pod is *the* trigger for a new node. The pod sits Pending for ~30s while a new node boots, then schedules. So a brief Pending state in events is normal; it's *sustained* Pending that's the problem.
- **Why not just lower the request?** Sometimes the request is correct and you actually do need more capacity. A senior tell is asking "is this request grounded in measured usage?" rather than rubber-stamping a lower number.
