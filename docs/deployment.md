# Deployment

This document covers the deployment of the relay, the one component of
GChat that runs on a server. The relay receives Workspace Events notices
from Google and passes them to GChat. The document is for the owner of the
organization's Google Cloud project, and for the release manager of the
Hetzner host.

The Mac app is not deployed. It is released as a disk image, which is in
release.md. Why the relay exists is in design.md. Its interface is in
api-contract.md.

This is a procedure for people, not a script. Deployment, Caddy, DNS, server
secrets and backups belong to the release manager. The repository supplies
the container and states what it needs.


## Packaging

    Component         src/python/relay
    Container         src/docker/relay/Dockerfile
    Compose file      src/docker/docker-compose.yml (project name gchat)
    Host port         8086 (in the ports registry)
    Address           https://gchat-relay.themullers.org
    Version check     GET /healthz shows the commit and its date


## Cloud setup, once for each Cloud project

The owner of the Cloud project does these steps in the Google Cloud console,
in the project that holds the GChat OAuth client. The relay must be running
at its public address before step 9, because Pub/Sub starts pushing at once.

1. Link a billing account to the project. Pub/Sub needs one, even when the
   use stays inside the free tier (about 10 GiB of messages a month). The
   expected use for about 30 people is under 1 GiB a month.
   - Open the menu at the top left and click Billing. With the project
     selected, the page shows the linked billing account.
   - If the project has no billing account, click Link a billing account,
     select or create one, and click Set account.
   - Make sure that the link is in place: go to Billing > Account
     management of the billing account, and find the project in the list
     "Projects linked to this billing account".

   The owner of the billing account pays any charges. For Zia Consulting,
   the owner of the project linked a personal billing account in October
   2026, so that the company carries no cost or risk.

2. Make a budget alert. A budget sends email, but it does not stop
   spending.
   - In Billing, click Budgets & alerts, then Create budget.
   - Name: GChat. Scope: this project only, all services. Click Next.
   - Budget type: Specified amount. Target amount: a small amount, for
     example 5 to 20 US dollars. Click Next. The Zia Consulting project has
     20.
   - Keep the thresholds 50%, 90% and 100% of actual spend, and keep the
     email to billing admins and users. Click Finish.

3. Go to APIs & Services > Library. Enable "Cloud Pub/Sub API" and "Google
   Workspace Events API". Do not use Pub/Sub Lite, which is a different
   product that Google is retiring.
4. Optional: set a hard limit with a quota. A lower quota makes Pub/Sub
   refuse traffic above a rate, so a fault cannot cause a large bill.
   Google does not allow quota changes on a free trial billing account. A
   free trial charges nothing, and stops paid services at its end (to-do.md).
   - Go to APIs & Services > Cloud Pub/Sub API > Quotas & System Limits.
   - Filter for "Regional publisher throughput, kB per minute per region".
     There is one row for each region. The region where Google Chat
     publishes is not known, so select all rows.
   - Click Edit quotas and set 1000 (1 MB a minute). The expected use is a
     few kB a minute.
   If the limit is too low, Pub/Sub refuses events, and GChat gets the
   messages later, through its refresh.
5. Go to Pub/Sub > Topics and click Create topic. Pub/Sub is a product in
   the main menu of the console, not a page under APIs & Services. If the
   menu does not show it, click "View all products", or open
   https://console.cloud.google.com/cloudpubsub/topic/list. For Topic ID, type
   gchat-events. Clear "Add a default subscription". Click Create.
6. Open the topic, open its Permissions, and click Add principal. For the
   principal, type chat-api-push@system.gserviceaccount.com. For the role,
   select Pub/Sub Publisher. Click Save. This lets Google Chat publish events
   to the topic.

   If the console refuses this principal, the organization policy
   "Domain restricted sharing" (iam.allowedPolicyMemberDomains) is on. It
   allows roles only for accounts of the organization, and this account
   belongs to Google. An admin with the Organization Policy Administrator
   role can allow it for this project.

   Not verified yet: that this is the right principal for Workspace Events.
   Google's documentation names it for Chat. If GChat later fails to make
   its Workspace Events subscription with the error INVALID_PUBSUB_TOPIC,
   this grant is the first thing to look at.
7. Go to IAM & Admin > Service Accounts and click Create service account.
   For the name, type gchat-relay. Click Done without granting any role, and
   do not make a key. Pub/Sub signs its pushes as this account. The relay
   only checks the signature. The person who makes the push subscription in
   step 9 needs the role Service Account User on this account. A project
   Owner has it already.
8. Allow Pub/Sub to sign as the service account.
   - Go to IAM & Admin > IAM, and select "Include Google-provided role
     grants". Copy the address of the principal
     service-<project number>@gcp-sa-pubsub.iam.gserviceaccount.com. This is
     the service agent of Pub/Sub for the project.
   - Go to IAM & Admin > Service Accounts, open the gchat-relay account, and
     open "Principals with access".
   - Click Grant access. For the principal, paste the address of the service
     agent. For the role, select Service Accounts > Service Account Token
     Creator. Click Save.

   The grant applies to the gchat-relay account only. The service agent
   already has the project role Cloud Pub/Sub Service Agent. Not verified
   yet: whether that role is enough without this grant. The grant removes
   the doubt.
9. Go to Pub/Sub > Subscriptions and click Create subscription:
   - Subscription ID: gchat-relay.
   - Topic: gchat-events.
   - Delivery type: Push.
   - Endpoint URL: https://gchat-relay.themullers.org/v1/pubsub/push
   - Enable authentication: on. Service account: gchat-relay. Audience:
     type the endpoint URL again,
     https://gchat-relay.themullers.org/v1/pubsub/push. It must equal
     PUSH_AUDIENCE on the relay.
   - Message retention duration: 1 day.
   - Retry policy: retry after exponential backoff delay.
   Click Create.

The values for the release manager:

    PUSH_SERVICE_ACCOUNT  the email address of the service account from step 7
    PUSH_AUDIENCE         https://gchat-relay.themullers.org/v1/pubsub/push
    PUBSUB_SUBSCRIPTION   projects/<project ID>/subscriptions/gchat-relay
    ALLOWED_CLIENT_IDS    the OAuth client ID of GChat in this project
    ALLOWED_DOMAINS       the Workspace domain, for example ziaconsulting.com

None of these values is a secret. The host holds no Google credentials.

For Zia Consulting, the project ID is chat-510420, and the setup was done on
October 7, 2026, except the optional quota limit (to-do.md). The values are
in src/docker/.env on the owner's Mac and on the host. That file is not in
git.

To test the path from Pub/Sub to the relay, publish a message by hand: open
the topic, open Messages, click Publish message, and publish any text. The
log of the relay then shows "POST /v1/pubsub/push" with 204. A 401 or 403
means that the relay refused the token. This test passed on October 7,
2026.

One relay accepts pushes from one Pub/Sub subscription, so it serves the
organization of one Cloud project. A second organization needs a second
relay, or a change to the relay (to-do.md).


## On the host, for the release manager

1. Pull the repository on the host.
2. Copy src/docker/.env.example to src/docker/.env and fill in the five
   values above.
3. Start the relay:

       cd src/docker
       podman compose up -d --build relay

4. Add the Caddy block and reload Caddy:

       gchat-relay.themullers.org {
           reverse_proxy host.containers.internal:8086
       }

   Caddy passes the event stream through without buffering. Nothing more is
   needed for it.
5. Add a DNS record for gchat-relay.themullers.org that points to the host.
6. Make sure that the relay starts again after a reboot of the host. The user
   that runs Podman needs lingering, and the service that starts the containers:

       loginctl enable-linger <user>
       systemctl --user enable --now podman-restart.service

   That service starts only containers with the restart policy "always". This
   is the default in the compose file. Do not set RESTART_POLICY to another
   value on the host.

7. Make sure that the relay works:

       curl https://gchat-relay.themullers.org/healthz

   The answer shows "ok" and the commit. The log of the relay shows a warning
   if PUSH_SERVICE_ACCOUNT is empty.

A development or test relay on the same host is possible: a second
subdomain, host port and push subscription, and its own copy of the
repository. Claim the port in the ports registry first.


## Reading the log

    podman compose logs --tail 50 relay

- Lines with 127.0.0.1 and /healthz are the health check of the container.
- All requests from outside show the address of Caddy, not of the sender.
- For each request that it refuses or does not know (401, 403, 404, 405),
  the relay adds a line "refused ..." with the User-Agent and the
  X-Forwarded-For header. These show whether the request came from Google, a
  browser or a scanner.
- For each event, the relay logs its type, the Workspace Events subscription
  and the number of clients that got it. The subscription names work like
  keys (design.md), so only the release manager must be able to read the
  log.


## Updates

On the host, run update.sh at the root of the repository. It stops the
relay, pulls the repository, builds the image and starts the relay. Copies
of GChat that are connected lose their stream and connect again. They catch
up by refreshing, so no message is lost.


## Run it on a development Mac

Google cannot push to a development Mac, so a Mac can test only the stream
and the checks, with PUSH_SERVICE_ACCOUNT empty in src/docker/.env:

    cd src/docker
    docker compose up -d --build relay
    curl http://localhost:8086/healthz

A test of the whole chain needs a relay at a public HTTPS address, on the
host. The tests run in a container:

    docker compose --profile tools run --rm --build tests
