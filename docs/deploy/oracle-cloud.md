# Running Finanzas on Oracle Cloud (Always Free)

One small Arm server on Oracle Cloud, private to the two of you through Tailscale, with
daily backups copied to Google Drive. Expected cost: **0**, with guards so a mistake is
refused instead of billed.

Checked against Oracle's documentation and price list on **2026-12-08**. Oracle changes
these terms; if a number below doesn't match what the console shows, trust the console and
fix this page.

## What you get, and the rules that matter

| | Value |
|---|---|
| Server | `VM.Standard.A1.Flex`, **1 OCPU, 6 GB** (Arm), Ubuntu 24.04 |
| Disk | Default boot volume (about 47-50 GB) |
| Access | Private, only from devices on your Tailscale network, over HTTPS |
| Backups | The app's daily copies, copied every night to Google Drive with rclone |

Oracle's rules this setup is built around:

- **Free allowance for A1:** the docs say 1,500 OCPU-hours and 9,000 GB-hours a month,
  "equivalent to 2 OCPUs and 12 GB". The price list still says 3,000 and 18,000. Plan for
  the lower one; 1 OCPU and 6 GB is half of it.
- **Home region only.** Always Free resources exist only in the region the account was
  created in, and it can't be changed. The same server in another region is billed.
- **Idle servers are reclaimed.** An Always Free server counts as idle when, over 7 days,
  CPU (95th percentile), network **and** memory are all under 20% (memory counts on A1
  only). The `keepalive` service holds memory above that line. Oracle's docs don't say
  that a paid account is exempt, so it runs either way.
- **Idle accounts can be closed.** "Accounts left idle for 30 days or more may be deemed
  abandoned." Sign in to the console at least once a month.
- **Upgrading to Pay As You Go can't be undone.** Always Free stays free after upgrading;
  only use above it is billed.

What a mistake would cost on Pay As You Go (USD, Oracle price list, 2026-12-03):

| Mistake | About per month |
|---|---|
| Extra A1 server, 1 OCPU and 6 GB | 14 |
| An AMD E4 server, 1 OCPU and 16 GB | 36 |
| An AMD E5 server, 1 OCPU and 12 GB | 40 |
| 100 GB of disk over the free 200 GB | 4.25 |

The quota policy in step 2 refuses all of these.

---

## 1. Check the account (it was reinstated)

In the Oracle Cloud console:

1. **Home region:** profile menu (top right) → **Tenancy: …** → **Home region**. Write it
   down, with its identifier (for Santiago it is `sa-santiago-1`). If it isn't the region
   you wanted, use it anyway: building anywhere else is billed, and the extra distance
   doesn't matter for this app.
2. **Availability domain:** **Compute → Instances → Create instance** shows it under
   **Placement**, for example `abcd:SA-SANTIAGO-1-AD-1`. Write down the whole name and
   cancel. Santiago has one.
3. **Leftovers:** search the console for **Tenancy Explorer**, pick the root compartment
   and look for instances, boot volumes, block volumes and backups left from before.
   Delete anything you don't recognise. Check every region listed under **Regions**
   (top bar), not only the home one.
4. **Billing:** **Billing & Cost Management → Cost analysis** for the last months should
   show 0.

## 2. Quotas, before anything else

Quotas make Oracle refuse anything outside the free plan. Set them up **before** upgrading
the account.

1. Search the console for **Quota policies** and open it in the **root compartment**.
2. **Create quota policy**, name it `finanzas-free-only`.
3. Paste the statements from [`deploy/oci-quotas.txt`](../../deploy/oci-quotas.txt)
   (only the lines that don't start with `#`), replacing `<AD>` with the availability
   domain from step 1.2 and `<REGION>` with the region identifier from step 1.1.
4. Save. Then try to start creating an AMD instance (for example `VM.Standard.E5.Flex`):
   the console should refuse it with a quota error. Cancel.

## 3. Budget alert

Quotas block things; a budget tells you if something gets billed anyway.

1. **Billing & Cost Management → Budgets → Create budget**.
2. Root compartment, monthly, amount **5** (USD).
3. Alert rules: **Actual spend**, **20%** of the budget (1 USD), and a second rule at
   **100%**. Send both to your email.

## 4. Upgrade to Pay As You Go

**Billing & Cost Management → Upgrade and manage payment.** This can't be undone. It
gives better access to A1 capacity (the free tier often says "out of host capacity") and
to Oracle Support. Your card may get a temporary authorisation hold.

After upgrading, check that the quota policy from step 2 is still there.

## 5. Create the server

**Compute → Instances → Create instance:**

- **Name:** `finanzas`.
- **Image:** Canonical Ubuntu 24.04 (Oracle picks the aarch64 build for A1).
- **Shape:** **Ampere → VM.Standard.A1.Flex**, **1 OCPU, 6 GB**. It must carry the
  **Always Free-eligible** label.
- **Networking:** create a new VCN with a public subnet and **assign a public IPv4
  address** (needed for the first SSH login).
- **SSH keys:** upload your public key (`~/.ssh/id_ed25519.pub`).
- **Boot volume:** leave the default size. Don't turn on a backup policy (the backups go
  to Google Drive instead).
- **Management / Oracle Cloud Agent:** make sure **Compute Instance Monitoring** is
  enabled. Oracle needs its memory figure to see that the server isn't idle.

If it says **out of host capacity**, try again later; capacity comes and goes.

## 6. Set up the server

Log in with the public IP shown on the instance page:

```bash
ssh ubuntu@<public-ip>
```

Update it and install Docker, Tailscale and rclone:

```bash
sudo apt update && sudo apt -y upgrade
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker ubuntu
curl -fsSL https://tailscale.com/install.sh | sh
sudo apt -y install rclone
```

Log out and in again (so the `docker` group applies), then:

```bash
git clone https://github.com/jettpistol/personal-finance-dashboard.git
cd personal-finance-dashboard
cp .env.example .env
nano .env
```

In `.env`, set at least:

- `SECURE_COOKIES=true`
- `PUBLIC_URL=` the Tailscale address from step 7 (fill it in after that step)
- `KEEPALIVE_MB=1200`
- `TELEGRAM_BOT_TOKEN`, `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` if you use them

Leave `APP_BIND=127.0.0.1`: the app is reached only through Tailscale.

Start it with the `oracle` profile (the first build takes several minutes on 1 OCPU):

```bash
docker compose --profile oracle up -d --build
docker compose --profile oracle ps
docker compose --profile oracle logs keepalive
```

`ps` should list `app` and `keepalive`, and the log should say `keepalive: holding 1200 MB`.

## 7. Private HTTPS address with Tailscale

1. On the server:

   ```bash
   sudo tailscale up
   ```

   Open the link it prints and sign in.
2. In the Tailscale admin console, **DNS**: turn on **MagicDNS** and **HTTPS
   Certificates**.
3. On the server:

   ```bash
   sudo tailscale serve --bg 3000
   ```

   It prints the address, for example `https://finanzas.tailxxxx.ts.net`.
4. Put that address in `.env` as `PUBLIC_URL`, then restart the app:

   ```bash
   docker compose --profile oracle up -d
   ```

5. Install Tailscale on both your phones and computers. Invite your partner to the tailnet
   (admin console → **Users → Invite**).
6. If you use **Ajustes → Gmail**, add the new return address shown there to the Google
   OAuth client's **Authorised redirect URIs**, and reconnect.

Once SSH over Tailscale works (`ssh ubuntu@finanzas`), remove the **port 22** ingress rule
from the subnet's security list in Oracle. After that the server accepts nothing from the
internet.

## 8. Bring your existing data (if you already use the app)

Skip this step on a fresh start.

1. Stop the app on your computer.
2. On the server: `docker compose --profile oracle stop app`
3. From your computer, copy the whole data folder, including `secret.key`, so the
   Mercado Pago and Gmail connections keep working:

   ```bash
   rsync -a server/data/ ubuntu@finanzas:personal-finance-dashboard/data/
   ```

4. On the server: `docker compose --profile oracle up -d`
5. **Stop running the app on your computer from then on.** Two copies drift apart, and both
   would sync Mercado Pago and send alerts.

## 9. Backups off the server

The app already keeps daily copies in `data/backups`. Copy them off every night:

1. Set up the Google Drive remote on the server:

   ```bash
   rclone config
   ```

   New remote `gdrive`, type `drive`, scope `drive.file`. When asked **Use web browser to
   automatically authenticate?** answer **n**, run the `rclone authorize "drive"` command
   it shows on your own computer, and paste the result back.
2. Test it once:

   ```bash
   deploy/offsite-backup.sh gdrive:finanzas
   ```

3. Schedule it (`crontab -e`), every day at 04:30 server time (UTC, 01:30 in Argentina):

   ```
   30 4 * * * /home/ubuntu/personal-finance-dashboard/deploy/offsite-backup.sh gdrive:finanzas >> /home/ubuntu/offsite-backup.log 2>&1
   ```

4. **Save the encryption key in your password manager:**

   ```bash
   sudo cat data/secret.key
   ```

   The script never copies it to Drive, so Drive alone can't open the stored tokens.
   Without it, a restored copy works but Mercado Pago and Gmail must be reconnected.

## 10. Test a restore (do this once, now)

A backup you've never restored isn't a backup yet. This uses a separate copy and doesn't
touch the live app.

```bash
mkdir -p ~/restore-test/data/profiles
rclone copy gdrive:finanzas/backups ~/restore-test/backups
ls ~/restore-test/backups
```

Take the latest date and copy each file to its live name (`core-` is the logins,
`finanzas-` the original profile, `perfil-N-` the others):

```bash
D=2026-12-08   # the latest date in the list
cp ~/restore-test/backups/core-$D.sqlite ~/restore-test/data/core.sqlite
cp ~/restore-test/backups/finanzas-$D.sqlite ~/restore-test/data/finanzas.sqlite
# for each perfil-N-$D.sqlite:
cp ~/restore-test/backups/perfil-2-$D.sqlite ~/restore-test/data/profiles/perfil-2.sqlite
sudo cp data/secret.key ~/restore-test/data/
```

Run it on another port, with automatic tasks off so it doesn't sync or send alerts:

```bash
docker run --rm -d --name restore-test -e DISABLE_SCHEDULER=true \
  -p 127.0.0.1:3001:3000 -v ~/restore-test/data:/data personal-finance-dashboard-app
```

From your computer, `ssh -L 3001:localhost:3001 ubuntu@finanzas`, open
`http://localhost:3001`, log in and check your latest movements are there. Then clean up:

```bash
docker stop restore-test
sudo rm -rf ~/restore-test
```

## 11. Check that the server isn't idle (after a day)

**Compute → Instances → finanzas → Metrics:** **Memory utilization** should sit around
30%, above the 20% line. If it shows no data, the monitoring plugin from step 5 is off.

## Every month

- [ ] Sign in to the Oracle console (avoids the 30-day idle-account rule). A calendar
      reminder helps.
- [ ] Check **Cost analysis** shows 0 and no budget email arrived.
- [ ] Look at `~/offsite-backup.log` and that Drive has recent files.

## Updating the app

```bash
cd ~/personal-finance-dashboard
git pull --ff-only
docker compose --profile oracle up -d --build
```

The server must be on the `main` branch (`git branch --show-current`).
