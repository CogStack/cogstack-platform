"""Check service placement in rendered charts, without a cluster or checkout edits."""

import base64
import os
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import yaml

DEPLOYMENT = Path(__file__).resolve().parents[2]
REQUIRED = "requiredDuringSchedulingIgnoredDuringExecution"
HOSTNAME = "kubernetes.io/hostname"

# Count runtime workloads, including installation jobs and operator-managed pods.
# A missing component must not silently reduce test coverage.
WORKLOADS = {
    "nifi": 1,
    "pgsql": 1,
    "opensearch": 1,
    "opensearch-dashboards": 1,
    "jupyter-hub": 4,
    "medcat-trainer": 5,
    "medcat-service": 1,
    "ocr-service": 1,
    "observability": 8,
    "openbao": 1,
}


def check_terms(terms, rule, name):
    if rule is None:
        assert not any(
            expr["key"] == HOSTNAME
            for term in terms
            for expr in term.get("matchExpressions", [])
        ), name
    else:
        # Terms are ORed, so a second unrestricted term would bypass placement.
        assert len(terms) == 1 and rule in terms[0]["matchExpressions"], (name, terms)


def check_manifest(service, manifest, rule, replicas):
    count = 0
    checked_spawner = False
    for obj in yaml.safe_load_all(manifest):
        if not obj:
            continue
        kind = obj["kind"]
        name = obj["metadata"]["name"]
        if service == "jupyter-hub" and kind == "Secret" and name == "hub":
            # KubeSpawner uses these settings when users start notebooks.
            config = yaml.safe_load(base64.b64decode(obj["data"]["values.yaml"]))
            check_terms(
                config["singleuser"]["extraNodeAffinity"]["required"], rule, "notebooks"
            )
            checked_spawner = True
        if kind in ("Deployment", "StatefulSet", "DaemonSet", "Job"):
            pod = obj["spec"]["template"]["spec"]
        elif kind in ("Prometheus", "Alertmanager"):
            pod = obj["spec"]
        else:
            continue
        count += 1
        affinity = pod.get("affinity", {})
        node = affinity.get("nodeAffinity", {})
        terms = node.get(REQUIRED, {}).get("nodeSelectorTerms", [])
        check_terms(terms, rule, name)
        if service == "opensearch":
            assert obj["spec"]["replicas"] == replicas
            assert affinity["podAntiAffinity"][REQUIRED]
        elif service == "observability" and kind == "DaemonSet":
            keys = {expr["key"] for expr in terms[0]["matchExpressions"]}
            assert {"eks.amazonaws.com/compute-type", "type"} <= keys
        elif service == "jupyter-hub":
            assert node["preferredDuringSchedulingIgnoredDuringExecution"], name
        elif service == "nifi" and rule is None:
            assert not {"affinity", "nodeSelector", "tolerations"}.intersection(pod)
    assert count == WORKLOADS[service], (service, count)
    if service == "jupyter-hub":
        assert checked_spawner


def check_placement(service, root):
    # Render in a copy so Helm cannot merge in a developer's local placement rules.
    chart = root / "charts" / service
    shutil.copytree(DEPLOYMENT / "charts" / service, chart)
    values = chart / "values.yaml"
    prefix = service.upper().replace("-", "_")
    command = ["helm", "template", service, chart]
    if service == "medcat-trainer":
        command.extend(["--set", "solr.collection=example"])

    def render(allow="", deny="", replicas=1, error=None):
        result = subprocess.run(
            ["bash", DEPLOYMENT / "scripts/utils/render_helm_values.sh", service],
            cwd=root,
            env={
                **os.environ,
                f"{prefix}_K3S_WHITELIST": allow,
                f"{prefix}_K3S_BLACKLIST": deny,
                "OPENSEARCH_K3S_REPLICA_COUNT": str(replicas),
            },
            text=True,
            capture_output=True,
            check=False,
        )
        if error:
            assert result.returncode and error in result.stderr, result
            return
        assert result.returncode == 0, result.stderr
        manifest = subprocess.check_output(command, text=True)
        rule = None
        if allow or deny:
            rule = {
                "key": HOSTNAME,
                "operator": "In" if allow else "NotIn",
                "values": [host.strip() for host in (allow or deny).split(",")],
            }
        check_manifest(service, manifest, rule, replicas)

    render()
    render(allow="worker-1")
    render(allow="worker-1, worker-2", replicas=2 if service == "opensearch" else 1)
    render(deny="worker-1,worker-2")
    last_valid = values.read_bytes()
    render("worker-1", "worker-2", error="Set only one")
    for invalid in ["worker-1,", "worker 1", "a" * 64, "node/1", " "]:
        render(deny=invalid, error="Invalid kubernetes.io/hostname")
    if service == "opensearch":
        render("worker-1,worker-1", replicas=2, error="distinct hostnames")
    assert values.read_bytes() == last_valid
    print(f"{service} placement checks passed")


if __name__ == "__main__":
    with TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "env").symlink_to(DEPLOYMENT / "env")
        for service in sys.argv[1:] or WORKLOADS:
            check_placement(service, root)
