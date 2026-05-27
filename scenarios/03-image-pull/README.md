# 03-image-pull — ErrImagePull / ImagePullBackOff

The deployment references an image tag that doesn't exist on the node (or registry).

## Symptom

```
$ kubectl -n chaos-lab get pods
NAME                          READY   STATUS              RESTARTS   AGE
chaos-app-7d54f8c5c9-9k9zb    0/1     ErrImageNeverPull   0          12s
```

With `imagePullPolicy: IfNotPresent` or `Always` you'd instead see `ErrImagePull` cycling into `ImagePullBackOff` — same cause, different exact state names.

## Diagnose

```bash
kubectl -n chaos-lab describe pod -l app=chaos-app | grep -A3 Events
```

Events section shows the smoking gun:

```
Failed     ...   Error: ErrImageNeverPull
Failed     ...   Container image "chaos-app:does-not-exist" is not present with pull policy of Never
```

For real registries (private GCR/ECR/Harbor), the most common variations are:
- `image not found` — bad tag/typo
- `unauthorized: authentication required` — missing imagePullSecret
- `manifest unknown` — image exists but for a different platform/arch (Apple Silicon ↔ amd64 nodes)

## Fix

```bash
./bin/chaos.sh heal
```

Restores `image: chaos-app:v1`. In a real cluster you'd:
1. Verify the tag exists in the registry (`docker manifest inspect <image>`).
2. If it's a permissions issue, check that the namespace has the right `imagePullSecret` and that the deployment references it.
3. If multi-arch, check `docker manifest inspect` for the platform field.

## Interview talking points

- **Why does `imagePullPolicy: Never` exist?** Local-dev clusters (kind, minikube) where you side-load images. Never accidentally pull a stale version from a registry. Production: use `IfNotPresent` (default for tagged images) or `Always` for `:latest`.
- **`ErrImagePull` vs `ImagePullBackOff`?** Same root cause. `ImagePullBackOff` is the kubelet's exponential back-off state between retries; `ErrImagePull` is the most recent failure. The status alternates between the two during the back-off cycle.
- **Multi-arch gotcha:** building on an Apple Silicon laptop and pushing without `--platform linux/amd64` ships an arm64-only manifest to your amd64 cluster. The pull "succeeds" (manifest list returned) but the kubelet rejects it with `no matching manifest`.
