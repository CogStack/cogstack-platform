# Configuration file for jupyter-hub
# source : https://github.com/jupyterhub/jupyterhub-deploy-docker/blob/main/basic-example/jupyterhub_config.py

import os
from traitlets.config import Config


def configure_notebook(spawner):
    role = "ADMIN" if spawner.user.admin else "USER"
    prefix = f"JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_{role}"
    spawner.cpu_limit = float(os.environ[f"{prefix}_CPU_LIMIT"])
    spawner.mem_limit = os.environ[f"{prefix}_RAM_LIMIT"].upper()

    choice = spawner.user_options.get("profile" if use_kubespawner else "image")
    if notebook_images and spawner.environment.get("JUPYTER_ALLOW_ROOT") == "true":
        # The stock image's start.sh switches users. Keep the configured UID
        # so files written by CogStack stay writable when switching images.
        if use_kubespawner:
            options = spawner.extra_container_config
            entrypoint, args = "command", "args"
        else:
            options = spawner.extra_create_kwargs
            entrypoint, args = "entrypoint", "command"
        if choice == "minimal":
            options[entrypoint] = ["tini", "-g", "--", "jupyterhub-singleuser"]
            options[args] = ["--allow-root"]
        else:
            options.pop(entrypoint, None)
            options.pop(args, None)

    if gpu_enabled:
        request_gpu = not notebook_images or choice == "cogstack-gpu"
        if use_kubespawner:
            if request_gpu:
                spawner.extra_resource_limits["nvidia.com/gpu"] = "1"
            else:
                spawner.extra_resource_limits.pop("nvidia.com/gpu", None)
        elif request_gpu:
            spawner.extra_host_config["device_requests"] = [
                docker.types.DeviceRequest(count=1, capabilities=[["gpu", "utility", "compute", "video"]])
            ]
        else:
            spawner.extra_host_config.pop("device_requests", None)


# The upstream chart configures KubeSpawner before loading this file.
c: Config
use_kubespawner = c.JupyterHub.get("spawner_class") == "kubespawner.KubeSpawner"
gpu_enabled = os.environ["JUPYTERHUB_DOCKER_ENABLE_GPU_SUPPORT"].lower() == "true"
notebook_image = c.KubeSpawner.image if use_kubespawner else os.environ["JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE"]
notebook_images = {}
if os.environ["JUPYTERHUB_DOCKER_SELECT_NOTEBOOK_IMAGE_ALLOWED"].lower() == "true":
    import jupyterhub

    notebook_images = {
        "cogstack": notebook_image,
        "minimal": f"jupyterhub/singleuser:{jupyterhub.__version__}",
    }
    if gpu_enabled:
        notebook_images["cogstack-gpu"] = f"cogstacksystems/jupyter-singleuser-gpu:{os.environ['JUPYTER_HUB_IMAGE_RELEASE_VERSION']}"

if use_kubespawner:
    if notebook_images:
        c.KubeSpawner.profile_list = [
            {"display_name": name, "slug": name, "kubespawner_override": {"image": image}}
            for name, image in notebook_images.items()
        ]

    def pre_spawn_hook(spawner):
        configure_notebook(spawner)
        # Kubernetes requires the memory request to fit within the limit.
        spawner.mem_guarantee = c.KubeSpawner.get("mem_guarantee")
        if spawner.mem_guarantee:
            spawner.mem_guarantee = min(spawner.mem_guarantee, spawner.mem_limit)

    c.KubeSpawner.pre_spawn_hook = pre_spawn_hook
else:
    import sys
    import docker
    import dockerspawner
    import traceback
    import logging
    #import traitlets
    from oauthenticator.generic import GenericOAuthenticator


    # JupyterHub requires a single-user instance of the Notebook server, so we
    # default to using the `start-singleuser.sh` script included in the
    # jupyter/docker-stacks *-notebook images as the Docker run command when
    # spawning containers.  Optionally, you can override the Docker run command
    # using the JUPYTER_HUB_DOCKER_SPAWN_CMD environment variable.
    SPAWN_CMD = os.environ.get("JUPYTER_HUB_DOCKER_SPAWN_CMD", "start-singleuser.py")

    # Compose passes the shared network to DockerSpawner.
    NETWORK_NAME = os.environ["COGSTACK_DOCKER_NETWORK"]

    # The IP address or hostname of the JupyterHub container in the Docker network
    HUB_CONTAINER_IP_OR_NAME = os.environ.get("JUPYTER_HUB_DOCKER_CONTAINER_NAME", "cogstack-jupyter-hub")

    NOTEBOOK_IDLE_TIMEOUT = int(os.environ["JUPYTER_HUB_NOTEBOOK_IDLE_TIMEOUT"])

    RUN_IN_DEBUG_MODE = str(os.environ.get("JUPYTERHUB_DOCKER_NOTEBOOK_DEBUG_MODE", "false")).lower()

    ENABLE_OIDC_AUTH = os.environ["JUPYTERHUB_ENABLE_OIDC_AUTH"]

    # Explicitly set notebook directory because we"ll be mounting a host volume to
    # it.  Most jupyter/docker-stacks *-notebook images run the Notebook server as
    # user `jovyan`, and set the notebook directory to `/home/jovyan/work`.
    # We follow the same convention.
    NOTEBOOK_DIR = os.environ.get("JUPYTER_HUB_DOCKER_NOTEBOOK_DIR", "/home/jovyan/work")
    SHARED_CONTENT_DIR = os.environ.get("JUPYTER_HUB_DOCKER_SHARED_DIR", "/home/jovyan/scratch")
    #WORK_DIR = os.environ.get("DOCKER_JUPYTER_WORK_DIR", "/lab/workspaces/auto-b/tree/" + str(NOTEBOOK_DIR.split("/")[-1]))
    WORK_DIR = "/lab/"

    ENV_PROXIES = {
        "HTTP_PROXY": os.environ.get("HTTP_PROXY", ""),
        "HTTPS_PROXY": os.environ.get("HTTPS_PROXY", ""),
        "NO_PROXY": ",".join(list(filter(len, os.environ.get("NO_PROXY", "").split(",") + [HUB_CONTAINER_IP_OR_NAME]))),
        "http_proxy": os.environ.get("HTTP_PROXY", os.environ.get("http_proxy", "")),
        "https_proxy": os.environ.get("HTTPS_PROXY", os.environ.get("https_proxy", "")),
        "no_proxy": ",".join(list(filter(len, os.environ.get("no_proxy", "").split(",") + [HUB_CONTAINER_IP_OR_NAME]))),
    }

    os.environ["NO_PROXY"] = ""
    os.environ["no_proxy"] = ""
    os.environ["HTTP_PROXY"] = ""
    os.environ["HTTPS_PROXY"] = ""
    os.environ["http_proxy"] = ""
    os.environ["https_proxy"] = ""

    c.DockerSpawner.image = notebook_image

    c.DockerSpawner.use_internal_ip = True
    c.DockerSpawner.network_name = NETWORK_NAME
    # Pass the network name as argument to spawned containers
    c.DockerSpawner.extra_host_config = {"network_mode": NETWORK_NAME}

    # # Mount the real users Docker volume on the host to the notebook user"s
    # # notebook directory in the container
    c.DockerSpawner.volumes = {"jupyterhub-user-{username}": NOTEBOOK_DIR, "jupyter-hub-shared-scratch": SHARED_CONTENT_DIR}

    # Remove containers once they are stopped
    c.DockerSpawner.remove = False

    if notebook_images:
        c.DockerSpawner.allowed_images = notebook_images
        # https://github.com/jupyterhub/dockerspawner/issues/423
        c.DockerSpawner.remove = True

    if RUN_IN_DEBUG_MODE == "true":
        # For debugging arguments passed to spawned containers
        c.DockerSpawner.debug = True
        c.Spawner.debug = True
        # Enable debug-logging of the single-user server
        c.LocalProcessSpawner.debug = True


    # Spawn single-user servers as Docker containers
    class DockerSpawner(dockerspawner.DockerSpawner):
        def start(self):
            # username is self.user.name
            self.volumes = {"jupyterhub-user-{}".format(self.user.name): NOTEBOOK_DIR}

            # Mount the real users Docker volume on the host to the notebook user"s
            # # notebook directory in the container
            #self.volumes = {f"jupyterhub-user-{self.user.name}": NOTEBOOK_DIR, "jupyter-hub-shared-scratch": SHARED_CONTENT_DIR}

            if self.user.name not in whitelist:
                whitelist.add(self.user.name)
                with open(userlist_path, "a") as f:
                    f.write("\n")
                    f.write(self.user.name)

            if self.user.name in list(team_map.keys()):
                for team in team_map[self.user.name]:
                    team_dir_path = os.path.join(SHARED_CONTENT_DIR, team)
                    self.volumes["jupyterhub-team-{}".format(team)] = {
                        "bind": team_dir_path,
                        "mode": "rw",  # or ro for read-only
                    }

            # this is a temporary fix, need to actually check permissions
            self.post_start_cmd = "chmod -R 777 " + SHARED_CONTENT_DIR

            return super().start()


    def pre_spawn_hook(spawner: DockerSpawner):
        configure_notebook(spawner)
        #username = spawner.user.name
        #spawner.environment["GREETING"] = f"Hello {username}"
        try:
            for key, value in ENV_PROXIES.items():
                spawner.environment[str(key)] = str(value)
            with open("/home/jovyan/test.txt", "w+") as f:
                for key, value in ENV_PROXIES.items():
                    f.write("export" + " " + str(key) + "=" + str(value) + "\n")
        except Exception:
            traceback.print_exc()


    """
        def pre_spawn_hook(spawner):
            username = str(spawner.user.name).lower()
            try:
                pwd.getpwnam(username)
            except KeyError:
                subprocess.check_call(["useradd", "-ms", "/bin/bash", username])
    """

    c.Spawner.default_url = WORK_DIR
    c.Spawner.pre_spawn_hook = pre_spawn_hook

    #c.Spawner.ip = "127.0.0.1"

    # This is buggy, setting the HTTP(s)_PROXY & NO_PROXY variables via pre/post
    #  spawn hook is better
    #c.Spawner.environment = ENV_PROXIES

    c.NotebookApp.allow_root = False

    # Local accounts and team memberships
    admin = {"admin"}
    whitelist = set()
    userlist_path = "/srv/jupyterhub/userlist"
    teamlist_path = "/srv/jupyterhub/teamlist"

    # Spawn single-user servers as Docker containers
    c.JupyterHub.spawner_class = DockerSpawner

    # set DockerSpawner args
    c.DockerSpawner.extra_create_kwargs = {"user": "root"}
    c.DockerSpawner.args = [
        "--NotebookApp.token=''",
    ]

    c.DockerSpawner.cmd = [SPAWN_CMD] if isinstance(SPAWN_CMD, str) else SPAWN_CMD

    c.DockerSpawner.notebook_dir = NOTEBOOK_DIR

    with open(userlist_path) as f:
        for line in f:
            if not line:
                continue
            parts = line.split()
            # in case of newline at the end of userlist file
            if len(parts) >= 1:
                name = str(parts[0]).lower()
                role = "user"

                if (len(parts) > 1):
                    role = parts[1]
                whitelist.add(name)
                if len(parts) > 1 and role == "admin":
                    admin.add(name)

    c.DockerSpawner.cpu_guarantee = 1
    c.DockerSpawner.mem_guarantee = "1.0G"

    # Get team memberships
    team_map = {user: set() for user in whitelist}
    with open(teamlist_path) as f:
        for line in f:
            if not line:
                continue
            parts = line.split()
            if len(parts) > 1:
                team = parts[0]
                members = set(parts[1:])
                for member in members:
                    team_map[member].add(team)

    c.DockerSpawner.environment = {
        "JUPYTER_ALLOW_ROOT": os.environ.get("JUPYTER_ALLOW_ROOT", "true"),
        "HOME": "/home/jovyan",
        "GRANT_SUDO": "1",
        "UID": "0", # workaround https://github.com/jupyter/docker-stacks/pull/420,
    }

    c.DockerSpawner.environment.update(ENV_PROXIES)

    if ENABLE_OIDC_AUTH == "true":
        if not os.environ.get("JUPYTERHUB_OAUTH_CLIENT_ID") or not os.environ.get("JUPYTERHUB_OAUTH_CLIENT_SECRET"):
            raise ValueError("Keycloak requires JUPYTERHUB_OAUTH_CLIENT_ID and JUPYTERHUB_OAUTH_CLIENT_SECRET")

        c.JupyterHub.authenticator_class = GenericOAuthenticator
        c.Authenticator.auto_login = True
        c.GenericOAuthenticator.client_id = os.environ["JUPYTERHUB_OAUTH_CLIENT_ID"]
        c.GenericOAuthenticator.client_secret = os.environ["JUPYTERHUB_OAUTH_CLIENT_SECRET"]
        c.GenericOAuthenticator.oauth_callback_url = os.environ["JUPYTERHUB_OAUTH_CALLBACK_URL"]

        public_url = os.environ["JUPYTERHUB_KEYCLOAK_URL_PUBLIC"]
        internal_url = os.environ["JUPYTERHUB_KEYCLOAK_URL_INTERNAL"]
        path = f"/realms/{os.environ['JUPYTERHUB_KEYCLOAK_REALM']}/protocol/openid-connect"
        c.GenericOAuthenticator.authorize_url = f"{public_url}{path}/auth"
        c.GenericOAuthenticator.token_url = f"{internal_url}{path}/token"
        c.GenericOAuthenticator.userdata_url = f"{internal_url}{path}/userinfo"
        c.GenericOAuthenticator.username_claim = "preferred_username"
        c.GenericOAuthenticator.manage_groups = True
        c.GenericOAuthenticator.allowed_groups = ["jupyterhub-users", "jupyterhub-admins"]
        c.GenericOAuthenticator.auth_state_groups_key = "oauth_user.groups"
        c.GenericOAuthenticator.admin_groups = ["jupyterhub-admins"]
        c.GenericOAuthenticator.scope = ["openid", "profile", "email", "groups"]
    elif ENABLE_OIDC_AUTH == "false":
        c.JupyterHub.authenticator_class = "firstuseauthenticator.FirstUseAuthenticator"
        c.FirstUseAuthenticator.dbm_path = "/srv/jupyterhub/passwords.dbm"
        c.Authenticator.admin_users = admin
        c.Authenticator.allowed_users = whitelist
    else:
        raise ValueError("JUPYTERHUB_ENABLE_OIDC_AUTH must be true or false")

    # User containers will access hub by container name on the Docker network
    c.JupyterHub.bind_url = "http://0.0.0.0:8000"
    c.JupyterHub.hub_ip = "0.0.0.0"
    c.JupyterHub.hub_connect_ip = HUB_CONTAINER_IP_OR_NAME

    jupyter_hub_proxy_api_port = int(os.environ.get("JUPYTERHUB_INTERNAL_PROXY_API_PORT", 8887))
    jupyter_hub_proxy_url = str(os.environ.get("JUPYTERHUB_PROXY_API_URL", "http://127.0.0.1:"))

    c.ConfigurableHTTPProxy.api_url = jupyter_hub_proxy_url + str(jupyter_hub_proxy_api_port)

    # ideally a private network address
    # c.JupyterHub.proxy_api_ip = "10.0.1.4"
    # c.JupyterHub.proxy_api_port = jupyter_hub_proxy_api_port

    # Persist hub data on volume mounted inside container
    data_dir = os.environ.get("JUPYTERHUB_DATA_VOLUME_CONTAINER", "")

    c.JupyterHub.cookie_secret_file = data_dir + "jupyterhub_cookie_secret"

    c.JupyterHub.services = []

    if NOTEBOOK_IDLE_TIMEOUT > 0:
        c.JupyterHub.services.append({
            "name": "idle-culler",
            "admin": True,
            "command": [
                sys.executable,
                "-m", "jupyterhub_idle_culler",
                f"--timeout={NOTEBOOK_IDLE_TIMEOUT}",
                f"--cull-every={os.environ['JUPYTER_HUB_NOTEBOOK_CULL_INTERVAL']}",
                "--url=http://127.0.0.1:8081/hub/api",
            ],
        })

    #------------------------------------------------------------------------------
    # Application(SingletonConfigurable) configuration
    #------------------------------------------------------------------------------
    # This is an application.

    c.JupyterHub.pid_file = "/srv/jupyterhub/jupyter_hub.pid"
    c.ConfigurableHTTPProxy.pid_file = "/srv/jupyterhub/jupyter_hub_proxy.pid"

    # The date format used by logging formatters for %(asctime)s
    #  Default: "%Y-%m-%d %H:%M:%S"
    # c.Application.log_datefmt = "%Y-%m-%d %H:%M:%S"

    # The Logging format template
    #  Default: "[%(name)s]%(highlevel)s %(message)s"
    # c.Application.log_format = "[%(name)s]%(highlevel)s %(message)s"

    jupyter_log_level = os.environ.get("JUPYTERHUB_LOG_LEVEL", "INFO")

    # Set the log level by value or name.
    #  Choices: any of [0, 10, 20, 30, 40, 50, "DEBUG", "INFO", "WARN", "ERROR", "CRITICAL"]
    #  Default: INFO
    c.Application.log_level = jupyter_log_level

    # Instead of starting the Application, dump configuration to stdout
    #  Default: False
    # c.Application.show_config = False

    # Instead of starting the Application, dump configuration to stdout (as JSON)
    #  Default: False
    # c.Application.show_config_json = False

    # Let"s start with the least privilege, especially on a single host having limited resources
    c.JupyterHub.allow_named_servers = False

    # Timeout (in seconds) to wait for spawners to initialize
    #
    #  Checking if spawners are healthy can take a long time if many spawners are
    #  active at hub start time.
    #
    #  If it takes longer than this timeout to check, init_spawner will be left to
    #  complete in the background and the http server is allowed to start.
    #
    #  A timeout of -1 means wait forever, which can mean a slow startup of the Hub
    #  but ensures that the Hub is fully consistent by the time it starts responding
    #  to requests. This matches the behavior of jupyterhub 1.0.
    #
    #  .. versionadded: 1.1.0
    #  Default: 10
    c.JupyterHub.init_spawners_timeout = 720

    # Timeout (in seconds) before giving up on a spawned HTTP server
    #
    #  Once a server has successfully been spawned, this is the amount of time we
    #  wait before assuming that the server is unable to accept connections.
    #  Default: 30
    c.Spawner.http_timeout = int(os.environ["JUPYTER_HUB_HTTP_TIMEOUT"])

    # Timeout (in seconds) before giving up on starting of single-user server.
    #
    #  This is the timeout for start to return, not the timeout for the server to
    #  respond. Callers of spawner.start will assume that startup has failed if it
    #  takes longer than this. start should return when the server process is started
    #  and its location is known.
    #  Default: 60
    c.Spawner.start_timeout = int(os.environ["JUPYTER_HUB_SPAWN_TIMEOUT"])


    #------------------------------------------------------------------------------
    # LocalProcessSpawner configuration
    #------------------------------------------------------------------------------

    # A Spawner that just uses Popen to start local processes as users.
    #
    # Requires users to exist on the local system.
    #
    # This is the default spawner for JupyterHub.

    # Seconds to wait for process to halt after SIGINT before proceeding to SIGTERM
    c.LocalProcessSpawner.interrupt_timeout = 120

    # Seconds to wait for process to halt after SIGKILL before giving up
    c.LocalProcessSpawner.kill_timeout = 120

    # Seconds to wait for process to halt after SIGTERM before proceeding to SIGKILL
    c.LocalProcessSpawner.term_timeout = 120
