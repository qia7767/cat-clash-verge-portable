# Linux Docker compatibility checks

Run on a Linux machine with Docker:

```sh
sh scripts/linux-service-docker/run.sh
```

The defaults use `debian:12-slim`, `ubuntu:24.04` and `alpine:3.20`. Pull those images first. Override them with `CAT_CLASH_TEST_IMAGES`; set `CAT_CLASH_RUNTIME` to an extracted Cat Clash `runtime` directory. The actual application runtime is mounted read-only and user data is never mounted.

The containers are disposable, have no external network, and use a read-only root filesystem plus isolated temporary filesystems. Cleanup tests drop all Linux capabilities and exercise the actual cleanup script with a **simulated systemd and uninstaller**. Separate TUN tests for the `system` and default `mips` stacks add only `NET_ADMIN` and `/dev/net/tun` inside each container's isolated network namespace. They also probe whether Mihomo runs and whether the GUI executable's shared libraries resolve in each distribution.

These checks do not start a real systemd service, authenticate with polkit, run the graphical interface, or test traffic over an external network. The TUN test verifies interface creation and looks for a route; it cannot establish that internet traffic is forwarded. Use dedicated virtual machines for those end-to-end tests. The host Docker daemon and the user launching containers must be trusted.
