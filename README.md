# n8n self-hosted (Docker) — ready for a small business

[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

**n8n** is a tool that automates repetitive office tasks: "every month, read this
spreadsheet and email me a summary", "when a form is filled in, save it and notify the team".
You build these automations — called **workflows** — by connecting boxes on a screen, with
no programming.

This project runs n8n on **your own server**, so your data stays with you and there is no
per-task fee. It comes with:

- n8n + a proper database (PostgreSQL), restarting by themselves if the server reboots;
- automatic HTTPS (the padlock in the browser) when you use your own domain;
- one-command **backup**, **restore** and **update**;
- a ready-made example: *on the 1st of each month, email a summary of hours worked per person*;
- a test mailbox (Mailpit) so you can try emails without sending real ones.

## What has been tested

| Part | Status |
|------|--------|
| Local stack (n8n, PostgreSQL, Mailpit), example workflow, email in Mailpit | **Tested** (by hand and in CI) |
| Backup, restore and update scripts (PowerShell and bash) | **Tested** (by hand; bash versions also in CI) |
| Caddy configuration file | Syntax validated only |
| **HTTPS with Caddy on a real server and domain** (section 4) | **Not tested yet** |
| Google Sheets instead of CSV (section 7) | **Tested** by hand on 22 Dec 2026: real Google account (OAuth), local n8n |
| Gmail instead of Mailpit, with the Gmail node (section 8) | **Tested** by hand on 22 Dec 2026: real Google account (OAuth), local n8n |
| **Gmail through SMTP with an App Password** (section 8, alternative) | **Not tested yet** — instructions only |

---

## Contents

1. [What you need to buy](#1-what-you-need-to-buy)
2. [Words you will see](#2-words-you-will-see)
3. [Install on your computer (to try it)](#3-install-on-your-computer-to-try-it)
4. [Install on a server (for real use)](#4-install-on-a-server-for-real-use)
5. [First login](#5-first-login)
6. [The example: monthly attendance email](#6-the-example-monthly-attendance-email)
7. [Use Google Sheets instead of the CSV file](#7-use-google-sheets-instead-of-the-csv-file)
8. [Send real email with Gmail](#8-send-real-email-with-gmail)
9. [Backup](#9-backup)
10. [Restore](#10-restore)
11. [Update n8n](#11-update-n8n)
12. [Keeping it secure](#12-keeping-it-secure)
13. [Troubleshooting](#13-troubleshooting)
14. [What is in this folder](#14-what-is-in-this-folder)

---

## 1. What you need to buy

| Item | Typical cost | Why |
|------|-------------|-----|
| A small cloud server (VPS) with **2 GB RAM**, Ubuntu 24.04 | **~5 €/month** (e.g. Hetzner, Contabo, OVH, DigitalOcean) | The computer where n8n runs 24/7. |
| A domain name, e.g. `yourbusiness.com` | **~10 €/year** (e.g. Namecheap, OVH, Cloudflare, any local registrar) | A friendly address like `automation.yourbusiness.com`, required for HTTPS. If you already own a domain, you can reuse it. |
| *(optional)* Off-site storage for backups | 0–3 €/month (Google Drive, Dropbox, the provider's backup option) | So a copy survives if the server is lost. |

n8n itself is free to self-host (its "Sustainable Use" license allows internal business use).

To only **try** it, you need nothing: your own Windows, Mac or Linux computer works.

## 2. Words you will see

| Word | Meaning |
|------|---------|
| **Workflow** | One automation: a chain of steps, drawn as connected boxes. |
| **Node** | One box/step in a workflow ("read file", "send email"). |
| **Trigger** | The first node: *what starts* the workflow (a schedule, a button, an incoming form). |
| **Execution** | One run of a workflow. n8n keeps a history so you can see what happened. |
| **Credential** | A saved login n8n uses to talk to another service (Gmail, Google Sheets). Stored **encrypted**. |
| **Publish** | Switches a workflow "on", so its trigger works by itself (e.g. every month). Unpublished workflows only run when you click *Execute*. |
| **Docker** | A program that runs n8n and its database in sealed boxes called **containers**, so installing and updating is one command. |
| **Volume** | Where Docker keeps the data (database, settings) so it survives restarts and updates. |
| **`.env` file** | A small text file with this installation's passwords. Never share it. |

## 3. Install on your computer (to try it)

1. Install **Docker Desktop**: <https://www.docker.com/products/docker-desktop/> and open it once.
2. Download this project (green **Code** button → *Download ZIP*) and unzip it, or `git clone` it.
3. Open a terminal **in the project folder**
   (Windows: right-click the folder → *Open in Terminal*; Mac: Terminal, then `cd` to the folder).
4. Create your `.env` file with real secrets.

   **Windows (PowerShell):**
   ```powershell
   Copy-Item .env.example .env
   $key = -join ((1..32) | ForEach-Object { '{0:x2}' -f (Get-Random -Max 256) })
   $pw  = -join ((1..16) | ForEach-Object { '{0:x2}' -f (Get-Random -Max 256) })
   (Get-Content .env) -replace '^N8N_ENCRYPTION_KEY=.*', "N8N_ENCRYPTION_KEY=$key" -replace '^POSTGRES_PASSWORD=.*', "POSTGRES_PASSWORD=$pw" | Set-Content -Encoding ascii .env
   ```
   **Mac / Linux:**
   ```bash
   cp .env.example .env
   sed -i.bak -e "s/^N8N_ENCRYPTION_KEY=.*/N8N_ENCRYPTION_KEY=$(openssl rand -hex 32)/" \
              -e "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$(openssl rand -hex 16)/" .env && rm .env.bak
   ```
   Then open `.env` and **copy the `N8N_ENCRYPTION_KEY` line into your password manager** (see [why](#12-keeping-it-secure)).

5. Start everything:
   ```bash
   docker compose up -d --wait
   ```
   The first time it downloads ~1 GB, so give it a few minutes. `--wait` returns when everything is healthy.

6. Load the example workflow:
   - Windows: `.\scripts\import-examples.ps1`
   - Mac/Linux: `./scripts/import-examples.sh`

7. Open:
   - **n8n:** <http://localhost:5678>
   - **Test mailbox (Mailpit):** <http://localhost:8025>

To stop: `docker compose stop`. To start again: `docker compose up -d`.
Your data is kept between stops.

## 4. Install on a server (for real use)

> ⚠️ **Not tested yet** on a real server with a real domain. The Caddy file passes Caddy's own
> syntax check, but the full HTTPS setup below has not been tried end to end.

You do this once; it takes about 30 minutes. If you are not comfortable with a terminal,
ask your IT person — every step is copy-paste.

1. **Create the server** at your provider: Ubuntu 24.04, 2 GB RAM. Note its **IP address**.
2. **Point your domain to it:** in your domain registrar's DNS settings, add an **A record**:
   name `automation` → value `<server IP>`. (This makes `automation.yourbusiness.com` lead to your server.
   It can take from minutes up to a few hours to work.)
3. **Connect to the server** (`ssh root@<server IP>`) and install Docker and the firewall:
   ```bash
   curl -fsSL https://get.docker.com | sh
   ufw allow OpenSSH && ufw allow 80/tcp && ufw allow 443/tcp && ufw --force enable
   ```
4. **Get the project** onto the server:
   ```bash
   git clone <this repository URL> /opt/n8n && cd /opt/n8n
   ```
5. **Create `.env`** exactly as in step 4 of the previous section (Mac/Linux commands), then edit it
   (`nano .env`) and switch the *Address* block to your domain:
   ```ini
   N8N_HOST=automation.yourbusiness.com
   N8N_PROTOCOL=https
   WEBHOOK_URL=https://automation.yourbusiness.com/
   N8N_PROXY_HOPS=1
   ```
6. **Start with HTTPS** (the `production` profile adds Caddy, which gets the certificate automatically):
   ```bash
   docker compose --profile production up -d --wait
   ```
7. Open `https://automation.yourbusiness.com`. You should see the padlock.

> On the server, n8n and Mailpit are only reachable from the server itself; the public can only
> reach n8n through Caddy (HTTPS). To look at Mailpit from your PC, use an SSH tunnel:
> `ssh -L 8025:localhost:8025 root@<server IP>` and open <http://localhost:8025>.

From now on, on the server add `--profile production` to `docker compose up` commands.

## 5. First login

The first time you open n8n it asks you to **create the owner account** (email + password).
This is the administrator. Use a strong, unique password and save it in your password manager.

Then, in **Settings → Personal**, turn on **two-factor authentication (2FA)**.

You can invite colleagues in **Settings → Users** (each gets their own login).

## 6. The example: monthly attendance email

**What it does:** on the **1st of each month at 08:00** (Lisbon time) it reads
`data/attendance.csv`, adds up the hours each person worked **in the previous month**, and emails
a table like this:

| Employee | Days worked | Hours |
|----------|------------:|------:|
| Ana Silva | 21 | 168h 20m |
| Bruno Costa | 20 | 153h 25m |
| … | | |

The CSV (all names fictitious) has one line per person per day:
```csv
date,employee,check_in,check_out
2026-11-02,Ana Silva,08:45,17:15
```

**Try it now:**
1. Open the workflow *Monthly attendance summary (CSV -> email)* in n8n.
2. At the bottom, click the arrow next to **Execute** → **From Run manually (test)**.
3. Every box turns green. Open <http://localhost:8025>: the email is there.

> If the file has no rows for last month, the example uses the most recent month it finds and says
> so in the email. That way the demo always produces something.

**Make it yours:**
- Open the **Settings** box and change `emailTo` (who receives it) and `emailFrom`.
- Replace `data/attendance.csv` with your real file (same column names).
  The `data` folder is shared with n8n as **read-only**; workflows cannot read files outside it.
- Click **Publish** (top right). From now on it runs by itself every month.
  Each run appears under **Executions**.

**How it works, box by box:**

| Box | Type | Job |
|-----|------|-----|
| 1st of every month, 08:00 | Schedule Trigger | Starts it monthly (only when published). |
| Run manually (test) | Manual Trigger | Lets you start it with a click. |
| Settings | Edit Fields (Set) | Your settings in one place. |
| Read attendance CSV | Read/Write Files from Disk | Reads the file. |
| Parse CSV | Extract from File | Turns each CSV line into a row (n8n calls rows **items**). |
| Sum hours per person | Code (JavaScript) | Adds up the hours and builds the email table. |
| Send summary email | Send Email (SMTP) | Sends it, using the *Mailpit SMTP* credential. |

## 7. Use Google Sheets instead of the CSV file

The ready-made workflow *Monthly attendance summary (Google Sheets -> Gmail)* reads a Google Sheet and
sends the summary with Gmail. `import-examples` (section 3, step 6) loads it together with the CSV one.

> **Tested** on 22 Dec 2026 with a real Google account and n8n running locally: all 216 rows were read,
> the totals matched the CSV version and the email arrived in Gmail.

**Prepare the sheet.** Use the same columns (`date`, `employee`, `check_in`, `check_out`) in the first
row. Keep `date` as plain text `YYYY-MM-DD` (*Format → Number → Plain text*). Times can be text
(`08:30`) or Google Sheets time values; the workflow accepts both.

**Create the Google login (OAuth), once.** In [Google Cloud Console](https://console.cloud.google.com/):

1. Create a **project** (e.g. "n8n").
2. In **APIs & Services → Library**, enable the **Google Sheets API**, **Google Drive API** (n8n uses it
   to list your documents) and **Gmail API**.
3. Set up the **OAuth consent screen**: user type **External**, and add your own Google address as a
   **test user**.
4. Create an **OAuth client ID** of type **Web application**, with this *Authorized redirect URI*:
   ```text
   http://localhost:5678/rest/oauth2-credential/callback
   ```
   On a server, use the *OAuth Redirect URL* that n8n shows in the credential screen (your HTTPS domain).
5. In n8n, create two credentials, **Google Sheets OAuth2 API** and **Gmail OAuth2 API**. Paste the same
   Client ID and Client Secret in both and click **Sign in with Google**.

> While the consent screen is in **Testing**, Google expires the login after 7 days, so a monthly run
> would fail until you sign in again. For real use, change the publishing status to **In production**
> (or choose user type **Internal** if you have Google Workspace).

**Set up the workflow:**

1. In **Settings**, change `emailTo` to whoever should receive the summary.
2. In **Read attendance sheet**, choose the Google Sheets credential, the document (*From list*) and the sheet.
3. In **Send summary email**, choose the Gmail credential.
4. Click **Execute → From Run manually (test)** to check, then **Publish**. This sends a **real** email.

> Running `import-examples` again resets this workflow, including the document and credentials you chose.

## 8. Send real email with Gmail

**With the Gmail node (tested):** the Google workflow in section 7 already sends with Gmail, using the
OAuth login you created there.

**With SMTP and an App Password (alternative, for the CSV workflow):**

> ⚠️ **Not tested yet.** These are instructions only; they have not been tried with a real Gmail account.

This uses an **App Password** (a separate password just for n8n,
which you can revoke at any time without changing your real password).

1. Your Google account must have **2-Step Verification** on.
2. Go to <https://myaccount.google.com/apppasswords>, create one named "n8n", copy the 16 letters.
3. In n8n: **Credentials → Create → SMTP**:

   | Field | Value |
   |-------|-------|
   | User | your full Gmail address |
   | Password | the 16-letter App Password |
   | Host | `smtp.gmail.com` |
   | Port | `465` |
   | SSL/TLS | **on** |

4. Open the **Send summary email** box and pick this new credential instead of *Mailpit SMTP*.
5. In **Settings**, set `emailFrom` to the same Gmail address (Gmail rewrites other senders).

For Google Workspace accounts, the same works with your company address
(your admin may need to allow App Passwords). Other providers (Outlook, your hosting's mailbox)
work the same way with their own SMTP host and port.

## 9. Backup

**What is saved** (in `backups/<date>_<time>/`):

| File | Contents |
|------|----------|
| `postgres.dump` | The whole database: workflows, credentials, users, history. This is what restore uses. |
| `workflows/*.json` | Each workflow as a readable file (can be imported anywhere). |
| `credentials/*.json` | Each credential, **still encrypted** with your `N8N_ENCRYPTION_KEY`. |

**Run it:**
- Windows: `.\scripts\backup.ps1`
- Mac/Linux/server: `./scripts/backup.sh`

**Do it automatically every night on the server** (keeps the last 30 days):
```bash
crontab -e
# add this line:
0 2 * * * cd /opt/n8n && ./scripts/backup.sh >> backups/backup.log 2>&1 && find backups -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} +
```

**Important:** a backup on the same server is lost with the server. Copy the `backups` folder
regularly to somewhere else (your PC, Google Drive, the provider's backup service).
Backups do **not** include `.env`; keep the encryption key in your password manager.

## 10. Restore

This **replaces** everything currently in n8n with the backup.

- Windows: `.\scripts\restore.ps1 backups\2026-12-01_020000`
- Mac/Linux/server: `./scripts/restore.sh backups/2026-12-01_020000`

It asks you to type `YES`, stops n8n, reloads the database, and starts n8n again.

**Restoring on a brand-new server?** Install as in section 4, but put your **original
`N8N_ENCRYPTION_KEY`** in `.env` before the first start, copy the backup folder into `backups/`,
then run the restore. Without the original key, workflows come back but saved credentials must be
re-entered.

*Only the JSON files?* Import them by hand:
`docker compose exec n8n n8n import:workflow --separate --input=<folder>` (after copying the folder
into the container with `docker compose cp`).

## 11. Update n8n

n8n releases updates every week. Updating every month or two is a good rhythm;
always update quickly for **security** releases.

1. Find the newest **stable** version at <https://github.com/n8n-io/n8n/releases>
   (ignore the ones marked *Pre-release*). Skim the notes for "breaking changes".
2. Run (example for version 3.7.0):
   - Windows: `.\scripts\update.ps1 3.7.0`
   - Mac/Linux/server: `./scripts/update.sh 3.7.0`

The script **makes a backup first**, downloads the new version, saves it in `.env`
(`N8N_VERSION=`), restarts n8n and waits until it is healthy. If it fails, it prints the two
commands to go back to the previous version and data.

> The version is pinned on purpose (never `latest`): nothing changes on your server unless you
> decide so. PostgreSQL, Mailpit and Caddy versions are pinned in `docker-compose.yml`; change
> them only for minor versions (e.g. 17.12 → 17.13). A PostgreSQL major upgrade (17 → 18) needs
> backup → new empty database → restore.

Also keep the server itself updated: `apt update && apt upgrade -y` once a month.

## 12. Keeping it secure

- **The encryption key (`N8N_ENCRYPTION_KEY`) is the most important secret.** n8n uses it to lock
  every saved credential (Gmail password, Google access…) inside the database.
  - **Lose it** → your backups restore workflows, but all credentials are unreadable and must be re-created.
  - **Leak it together with a backup** → someone can read those credentials.
  - Never change it after the first start. Store it in a password manager (Bitwarden, 1Password…).
- **Passwords:** strong and unique for the n8n owner account, with 2FA on. The database password
  is random and only used inside Docker; you never need to type it.
- **`.env` is never shared** or committed to Git (it is in `.gitignore`). Share `.env.example` instead.
- **Only Caddy is public.** n8n (5678) and Mailpit (8025) listen only on the server itself, and the
  firewall allows only SSH, HTTP and HTTPS.
- **Update** n8n (section 11) and the server (`apt upgrade`) regularly.
- **Backups off the server**, and test a restore once in a while (on your PC is fine).
- **Give credentials the least access needed** (e.g. a Google service account that only sees one sheet).
- Remove users who leave the company (**Settings → Users**) and revoke their App Passwords.

## 13. Troubleshooting

| Problem | What to do |
|---------|-----------|
| See what is running | `docker compose ps` — every line should say `healthy`. |
| See errors | `docker compose logs n8n --tail 100` |
| <http://localhost:5678> doesn't open | Is Docker Desktop running? Then `docker compose up -d --wait`. |
| HTTPS doesn't work on the server | Check the DNS A record points to the server (`ping automation.yourbusiness.com`), ports 80/443 open, `docker compose logs caddy`. |
| Workflow didn't run on the 1st | Is it **Published**? Check **Executions**. Times use `TIMEZONE` in `.env`. |
| "Access to the file is not allowed" | Files must be inside the `data` folder (seen by n8n as `/data/files/...`). |
| Email didn't arrive | Look at the failed execution in **Executions**; with Gmail, re-check the App Password. |
| Forgot the owner password | `docker compose exec n8n n8n user-management:reset` resets users (workflows are kept), then create the owner again. |

## 14. What is in this folder

```text
docker-compose.yml        the services: postgres, n8n, mailpit, caddy (production profile)
.env.example              template for .env (your secrets; .env itself is never committed)
caddy/Caddyfile           HTTPS configuration for your domain
data/attendance.csv       example attendance data (fictitious)
workflows/                example workflows (CSV -> email, Google Sheets -> Gmail), as JSON
credentials/              example credential (Mailpit SMTP; contains no secrets)
scripts/                  backup, restore, update, import-examples (.ps1 for Windows, .sh for Mac/Linux)
backups/                  where backups are written (ignored by Git)
.github/workflows/ci.yml  automatic tests on every push
```

**Automatic tests (CI):** on every push, GitHub Actions validates the configuration and scripts,
starts the whole stack, waits for n8n's `/healthz`, imports the examples, runs the CSV one and checks the
email reached Mailpit, then tests backup → simulated data loss → restore, and the update script.
