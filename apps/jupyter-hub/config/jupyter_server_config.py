import os

c = get_config()
c.ServerApp.allow_root = os.getenv("JUPYTER_ALLOW_ROOT", "false").lower() == "true"
