# 06-service-mismatch — Service selector doesn't match any pods

Pods are healthy. The Service has zero Endpoints. Traffic disappears.

## Symptom

```
$ kubectl -n chaos-lab get pods
chaos-app-56df66f9f9-czgk6   1/1     Running   0   5m
chaos-app-56df66f9f9-h7ssl   1/1     Running   0   5m

$ kubectl -n chaos-lab get endpoints chaos-app
NAME        ENDPOINTS   AGE
chaos-app   <none>      5m
```

Pods look fine. Curling the service hangs or refuses. **This is one of the most-common after-refactor outages.**

## Diagnose

```bash
# What are the pod labels?
kubectl -n chaos-lab get pods -l app=chaos-app -o jsonpath='{.items[*].metadata.labels}' | jq

# What is the service selecting?
kubectl -n chaos-lab get service chaos-app -o jsonpath='{.spec.selector}' | jq

# Do they match? (the answer here is "no")
```

The smoking gun: pod has `app=chaos-app`, service selector is `app=chaos-app-renamed`. No match → no endpoints → no traffic.

EndpointSlices (the modern replacement for Endpoints) give the same info:

```bash
kubectl -n chaos-lab get endpointslices -l kubernetes.io/service-name=chaos-app
```

## Fix

```bash
./bin/chaos.sh heal
```

In a real cluster: align the selector with the labels (or vice versa). If multiple deployments share a service, *all* their pods need the matching label.

## Interview talking points

- **The classic ways this happens:**
  - Someone renamed a label in a Helm chart but not in the bundled service.
  - A Kustomize overlay added a `commonLabels` transform that touched the deployment but not the service (or vice versa).
  - An operator deploys a new pod template without the existing label.
- **Why no error?** Service controller doesn't validate that any pods match the selector — services can exist before pods do, intentionally. So a typo is silent at apply time and only shows up when traffic dies.
- **Detect this proactively:** alert on `kube_endpoint_address_available == 0` (kube-state-metrics) for any non-empty service. If a service has zero ready endpoints for >1 minute, page someone.
- **Bonus:** if `kubectl get endpoints` shows nothing but `kubectl get endpointslices` shows entries, the legacy Endpoints controller might be disabled (clusters >=1.33 are starting to). Always check both during debug.
