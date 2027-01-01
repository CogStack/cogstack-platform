"""Exercise the installed notebook kernels without a Hub or a GPU device."""

from jupyter_client.manager import run_kernel


def check_kernel(name, code):
    with run_kernel(kernel_name=name, startup_timeout=60) as client:
        reply = client.execute_interactive(code, timeout=60)
        if reply["content"]["status"] != "ok":
            raise RuntimeError(f"{name} failed: {reply['content']}")


check_kernel(
    "python3",
    """
import os
import sys
import torch

assert sys.prefix == os.environ["VIRTUAL_ENV"]
gpu = os.getenv("GPU_BUILD") == "true" and os.getenv("CPU_ARCHITECTURE") == "amd64"
assert (torch.version.cuda is not None) == gpu
assert torch.arange(4).sum().item() == 6
print(sys.executable, torch.__version__)
""",
)

check_kernel(
    "ir",
    """
stopifnot(dplyr::n_distinct(c(1, 1, 2)) == 2)
print(R.version.string)
""",
)
