# deployer-nosystemd

**Experimental and untested on Daytona.** Tries to run Cloud Deployer **V1** without systemd or KVM.
It downloads the original project from https://github.com/rellomaxy7/tr1qz-deployers and patches its installer at run time.

## Use (as root)

    bash nosystemd.sh

Choose **1**. After a restart run `deployer-start`; to stop, run `deployer-stop`.

## Limits
- Public SSH on port 22000 will probably not work.
- Disk limits are not enforced.
- Everything stops when the sandbox stops.
- Testing only. Check your provider's terms before giving others access.

Never commit your `.env`, bot token or API keys.
