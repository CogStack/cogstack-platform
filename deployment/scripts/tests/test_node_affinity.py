"""Check the rendered StatefulSets without changing the checkout or using a cluster."""

import os
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import yaml

DEPLOYMENT = Path(__file__).resolve().parents[2]
REQUIRED = "requiredDuringSchedulingIgnoredDuringExecution"


def check_placement(service, root):
    # Render in a copy so Helm cannot merge in a developer's local placement rules.
    chart = root / "charts" / service
    shutil.copytree(DEPLOYMENT / "charts" / service, chart)
    values = chart / "values.yaml"

    def render(allow="", deny="", replicas=1, error=None):
        result = subprocess.run(
            ["bash", DEPLOYMENT / "scripts/utils/render_helm_values.sh", service],
            cwd=root,
            env={
                **os.environ,
                f"{service.upper()}_K3S_WHITELIST": allow,
                f"{service.upper()}_K3S_BLACKLIST": deny,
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
        manifest = subprocess.check_output(
            ["helm", "template", service, chart], text=True
        )
        (sts,) = [
            obj
            for obj in yaml.safe_load_all(manifest)
            if obj and obj["kind"] == "StatefulSet"
        ]
        assert sts["spec"]["replicas"] == replicas
        pod = sts["spec"]["template"]["spec"]
        affinity = pod.get("affinity", {})
        if service == "opensearch":
            assert affinity["podAntiAffinity"][REQUIRED]
        elif not allow and not deny:
            assert not {"affinity", "nodeSelector", "tolerations"}.intersection(pod)
        return affinity.get("nodeAffinity")

    assert render() is None
    for allow, deny, operator, hosts in [
        ("worker-1", "", "In", ["worker-1"]),
        ("worker-1, worker-2", "", "In", ["worker-1", "worker-2"]),
        ("", "worker-1,worker-2", "NotIn", ["worker-1", "worker-2"]),
    ]:
        replicas = 2 if service == "opensearch" and len(hosts) == 2 else 1
        affinity = render(allow, deny, replicas)
        rule = {"key": "kubernetes.io/hostname", "operator": operator, "values": hosts}
        terms = affinity[REQUIRED]["nodeSelectorTerms"]
        assert terms == [{"matchExpressions": [rule]}], terms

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
        for service in sys.argv[1:] or ["nifi", "opensearch"]:
            check_placement(service, root)
