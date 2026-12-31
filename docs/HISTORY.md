# Changelog


## (unreleased)

### Fix

* Traffic sizes are binary everywhere (1 TB = 1024 GB) [Hiddify-Official]

  Profile names, the Telegram bot and the Clean IP upload size use 1024.
  The limit in a profile name keeps its decimals (10.05GB no longer reads
  105GB, 2000 GB reads 1.953TB, not 2TB). The Clean IP probe accepts
  64 KiB and reads at most that much.

  From #326 by @Hiddify-Official.

### Other

* Fix(domains): mark and report a dead domain, and stop it slowing updates. [Hiddify-Official]

  A domain whose name servers are gone held up building the configs for
  minutes, and nobody was told about it.

  - a name is looked up for 8 s at most, and all the domains at once
  - the domains are checked in DNS every 30 minutes; a broken one is marked
    on the Domains page at once, and told in the bell and in Telegram, as is
    its recovery
  - public DNS is asked when the server's own DNS fails or stays silent
  - the IP4/IP6 part of a config name uses the last known addresses, and
    does not change while a domain gives no answer
  - tracebacks in the panel's output no longer show the values of variables

  from #354 by @Hiddify-Official

* Docs: describe the Cloud Agent development setup. [Cursor Agent]

  Add Cursor Cloud instructions to AGENTS.md and ignore /.cache/, where
  the installer scripts put their private Node.js. Say which parts belong
  to the Cursor image and that the admin path is a secret. Fix the panel
  tests' path in DEVELOPMENT.md (services/panel/src/tests).

  From #5650 by @hiddify-com.

* Fix(proxy): quote sec-ch-ua-platform like Chrome does. [Anton Bolshakov]

  The header is a structured-header string, so Chrome sends it with the
  quotes ("Windows"). The hiddify-core client template sent it bare, unlike
  the sec-ch-ua line next to it.

  The Xray client template had the same defect and is fixed too, with a
  test that renders both templates.

  from #45 by @blshkv

* Fix(admin_v2): open the Telegram bot on t.me when no app takes the link. [PluS98]

  The "Telegram Bot" menu item and the connect buttons only opened tg://,
  which does nothing without a Telegram app. They now try the app first and
  open the t.me page if the panel still has focus. The phone menu closes
  after the item is used.

  From #71 by @Plus98ir.

* Fix(i18n): correct the Simplified Chinese translation. [k4m7v2pz]

  Replace wrong machine translations (KCP, SingBox, Export, Status, parent and
  child panels, ...), restore HTML tags that had been translated, and give a
  text to settings that showed their key name. Language names keep their flags.

  from #28 by @k4m7v2pz

* Fix(panel): reject outbound geosite entries Xray does not have. [hiddify]

  An entry such as geosite:google-cn passed the syntax check, was written into
  the Xray routing and stopped Xray from starting. Outbound lists are now checked
  against the shipped geosite.dat / geoip.dat on save, and unknown entries already
  stored are left out of the generated config with a warning.

* Chore: update services/panel/src. [hiddify]

* Docs: add Persian swap guide for low-RAM servers. [alisadri5890]

  From #4905 by @alisadri5890. The guide is formatted as markdown, renamed
  to swap-guide_fa.md and linked from the Persian README. The commands are
  made safe for small servers (2 GB swap, dd with a 1M block size, no
  swapoff -a, no duplicate fstab line) and removal steps are added.

* Merge pull request #5776 from Hiddify-Official/feat/core-6.2.1. [Hiddify]

  chore(core): update hiddify-core to 6.2.1

* Chore(core): update hiddify-core to 6.2.1. [Hiddify-Official]

  Brings the sstp-server, ikev2-server and masque-server endpoints.

* Merge pull request #5777 from Hiddify-Official/fix/reserve-listen-ports. [Hiddify]

  fix(services): reserve the ports the services listen on

* Fix(services): tell the panel who has TCP 4500 too. [Hiddify-Official]

  IKEv2 can also listen there (hiddify/hiddifypanel#343). The panel leaves only its
  TCP fallback out then; hiddify-core would not start at all.

* Fix(services): reserve the ports the services listen on. [Hiddify-Official]

  Linux gives outgoing connections the ports 32768-60999, where many of our
  ports are. One that held the port of a proxy made hiddify-core exit with
  "address already in use", and all its proxies were down until it ended.
  The listen ports of the rendered configs are now reserved before the
  services start (ip_local_reserved_ports), and at boot through sysctl.d.
  Ports the admin reserved are kept.

  Also write down which other program has UDP 500 or 4500, so that the
  panel can leave its IKEv2 proxy out instead of breaking the core.

* Merge pull request #5779 from RamiNoodle733/fix/docker-log-rotation. [Hiddify]

  fix(docker): rotate the file logs so they cannot fill the disk

* Fix(docker): rotate the file logs so they cannot fill the disk. [RamiNoodle733]

  In Docker nothing bounded the logs under data/log, including rpxy-l4's: the
  logrotate setup is skipped there, the image has no logrotate and no cron runs
  in the container. Install logrotate and run the existing config every minute
  from the container entrypoint: rpxy-l4 out of file descriptors can write over
  1 GB a minute, too much for an hourly check.

* Merge pull request #5786 from Hiddify-Official/fix/core-reload-turns. [Hiddify]

  fix(hiddify-core): a reload waits until the core has started

* Fix(hiddify-core): a reload waits until the core has started. [Hiddify-Official]

  A SIGHUP that comes while hiddify-core still starts ends it, and every proxy is
  down until systemd starts it again 5 seconds later. With a Tor outbound a start
  takes seconds, so two changes close together were enough.

  The unit's reload returns when the core listens again now, and waits for a
  start that is on the way. systemd then runs one reload at a time, and makes one
  of those asked for meanwhile, whoever asks.

* Merge pull request #5788 from Hiddify-Official/fix/warp-false-errors. [Hiddify]

  fix(warp): one service that keeps WARP working by itself

* Fix(warp): one service that keeps WARP working by itself. [Hiddify-Official]

  Apply and reinstall ended in "WARP (usque) ERROR" on servers where WARP was
  fine, used up accounts and WARP+ places on the way, and WARP that really went
  down stayed down until the next Apply.

  daemon.sh, run by hiddify-warp.service, is now the only owner of the tunnel and
  the account. It checks the tunnel every 30 seconds and connects again, over UDP
  or TCP (MASQUE over HTTP/2). run.sh and change_ip.sh only ask it and print its
  answer.

  - A dead account is renewed or replaced without an Apply, three registrations a
    day at most; a new account takes over only when it works.
  - WARP+: whose a device is shows its licence, so replaced devices, removed and
    changed keys, a purge and devices of older versions give their place back. A
    key that breaks WARP is left out for a day.
  - An account or licence that an admin set up by hand is kept.
  - WARP that cannot connect is a warning: it no longer fails the install, which
    restarted a Docker container in a loop.
  - usque is installed when WARP is turned on after an install without it.
  - The status log hides the WARP+ key and does not depend on ip-api.com;
    IPv6-only servers connect.

* Fix(warp): verify WARP via Cloudflare trace and protect paid accounts. [FarazGolshahii]

* Merge branch 'dev' of github.com/hiddify/Hiddify-Manager. [hiddify]

* Docs: fix typos in documentation (#5765) [Ari (Hamid) Zare]

* Merge pull request #5774 from hiddify/docs/refresh-customize-docker-db. [Hiddify]

  docs: point the proxy customising guide to the site, fix the Docker a…

* Docs: Docker is no longer experimental. [lymanjre]

* Docs: point the proxy customising guide to the site, fix the Docker and external database pages. [lymanjre]

  - help_customize_proxies.md: the panel now has ready options for its three jobs; a short page that links to the maintained guide
  - DOCKER.md: drop the Bridge profile (docker-compose.bridge.yml is not in the repository)
  - EXTERNAL_DATABASE.md: services/panel/run.sh path; there is no 'hiddify apply-users' command

* Chore: update services/panel/src. [hiddify]

* Feat(warp): WARP per node, and a node can follow the parent's WARP again. [Hiddify-Official]

  A node's WARP was always a copy of the parent's: accepting Cloudflare's
  terms on the node answered 403 and saving warp_mode there had no effect.

  A node still follows the parent's WARP until its super admin saves WARP
  in the node's Settings. From then on (new hidden setting warp_node_own,
  migration _v218) an import of the parent's outbounds keeps the node's
  WARP. "Follow the parent's WARP" in Settings hands it back: it takes
  only the parent's outbounds, at once, and says why when it cannot.

  The parent's sync now only grants the WARP terms to a node and no longer
  takes back an acceptance given on the node.

  From #333 by @Hiddify-Official.

* Fix(docker): make the redis healthcheck use the real password. [unknowndevQwQ]

  The healthcheck ran redis-cli in exec form, so no shell expanded
  REDIS_PASSWORD and the literal text was sent as the password. redis-cli
  exits 0 on NOAUTH, so the container was reported healthy either way.
  Run it through a shell and require PONG.

  The redis-server command fix from the pull request is already in place.

  from #5503 by @unknowndevQwQ

* Chore: update services/panel/src. [hiddify]

* Chore: update services/panel/src. [hiddify]

* Fix(install): reject a corrupted or incomplete user UI bundle. [Morteza Bahmani]

  The old install_prebuilt.sh (panel v14.2.0) corrupts the bundle with sed and
  exits 0, so the install succeeded with a blank user page. Check the manifest,
  entry JS and CSS after installing, and also when the build looks up to date,
  so a broken one is installed again instead of being accepted on the next run.
  A successful prebuilt fallback after a failed source build is no longer
  reported as a failure.

  From #5761 by @mortezabahmani.

* Fix(custom-proxy): a new proxy gets the templates of its protocol, transport and TLS. [Hiddify-Official]

  From #332 by @Hiddify-Official.

  A new Trojan, WireGuard or WebSocket proxy was saved with the form's fixed
  VLESS + TCP + TLS link and a server inbound without a protocol: it showed up
  as "VLESS TCP TLS" and the server did not serve it. A new proxy now starts
  from the built-in proxy with the same combination (POST
  /custom-proxies/starter/), and validation warns about a server template
  without an inbounds/endpoints block.

  In IP and SNI gateway modes, which have no TLS field, the built-in's own TLS
  is taken. REALITY Termination, which has no client configs, is not a starter,
  and a late starter answer no longer undoes a later server core pick.

* Fix(admin_v2): same gap above and below the phone menu in every browser. [Hiddify-Official]

  The phone menu was 100lvh tall (the screen without the browser's bars), so
  in Chrome on Android its bottom gap and round corners ran off the screen.
  Size it from the visible screen (dvh) with one gap above and below, keeping
  clear of the home indicator, navigation bar and Telegram's insets. The
  desktop menu uses dvh too. Old browsers keep the vh height.

  From #324 by @Hiddify-Official.

* Fix(admin_v2): phone-safe traffic and number fields in Users. [Hiddify-Official]

  Android keyboards send no keypress, so PrimeVue's InputNumber lost digits
  in Chrome on phones. The user form, bulk create and "add limits" dialogs
  now use TrafficInput and NumberStepper, and the Telegram id is a plain
  numeric text field. An empty limit or package length is no longer saved as
  0, unlimited shows as "Unlimited", and a late details request no longer
  fills another user's form.

  A typed or stepped-to 0 GB stays 0, a stray key typed inside a Telegram id
  no longer cuts it, and the add form no longer stays on the loading
  skeleton after closing a slow edit.

  From #328 by @Hiddify-Official.

* Fix(i18n): admin panel texts missing in 26 languages. [Hiddify-Official]

  Translate the admin_v2 texts that had no translation, and move the
  hardcoded English texts (IP info, install guide, Telegram prompt, SSH and
  share-link errors) and the missing QR camera buttons into keys. Translate
  the install guide for bn, ur and my too, and let the Telegram preview's
  buttons wrap longer labels.

  From #330 by @Hiddify-Official.

* Fix(clean-ip): pick and cache clean IPs per operator, also for node domains. [Hiddify-Official]

  From #331 by @Hiddify-Official.

  - Subscription caches are keyed by the user's operator, so users no
    longer get another operator's clean IP.
  - The parent sends the user's operator to nodes, which otherwise picked
    for the parent's address.
  - The CDN IP field is read line by line; a range gives one address and a
    field without a usable address falls back to the domain.

* Fix(settings): saving a Telegram bot token no longer fails with "10" [Hiddify-Official]

  vue-i18n reads a bare "@" as a linked message, so the "bot connected"
  toast threw right after the settings were saved. Escape it in all
  languages and add a test for it.

  When the bot does not connect, Settings now says why and how to fix it,
  with a "Try again" button: the panel reports the result for a token that
  was sent again, not only for a changed one. The bot token is also removed
  from the connection error before it is shown or logged.

  The Telegram bot page had the same "@" error in three strings.

  From #149 by @Hiddify-Official.

* Fix(settings): cache settings per node so a saved switch no longer flips back. [Hiddify-Official]

  hconfig(), get_hconfigs() and get_hconfigs_json() resolved the current
  child inside the cached function, so the panel and its nodes shared one
  cache entry. The child is now resolved before the cache is used, and the
  client config builder keys its cache by child too.

  Protocol switches are compared with the database on save, the page
  reports a switch that was not saved and marks one whose proxies are all
  off. Written settings are cleared again when the transaction ends, and
  releasing a SAVEPOINT no longer clears or drops the pending cache clear.

  From #329 by @Hiddify-Official.

* Merge pull request #5762 from Hiddify-Official/fix/fresh-install-errors-warnings. [Hiddify]

  fix(install): fresh-install errors and false ⚠/✗ in the install window

* Fix(install): a crash-looping service shows red again; exact package-name lookups. [Hiddify-Official]

  Review of this branch:
  - get_pretty_service_status: a unit waiting to restart after a crash is also
    "activating"; show it red as auto-restart instead of the new neutral colour
  - restart.sh: stop polling and report red when the unit is in auto-restart, so a
    short running moment of a crash loop is not reported green
  - package_manager.sh: the packages.lock entry and the latest-version lookups match
    the full name and version, not a prefix

* Fix(install): only real problems are yellow or red in the install window. [Hiddify-Official]

  The install progress window (cli_progress) counts every yellow line as a warning
  and every red one as an error, so progress messages and expected states made
  users think the panel was broken.

  - info(): a cyan helper for progress, headings and expected states; warning() and
    error() are only for real problems
  - the panel links: http in magenta, self-signed in cyan (not red / yellow)
  - status.sh / WARP status headings, Node.js / npm / swap progress, the wait for
    a service, the dev-checkout note and WARP retries use info()
  - a service that is activating / reloading is not shown red
  - restart.sh: the old state is plain; the new one is compared exactly ("inactive"
    matched *active*: the wait ended at once and a stop waited 10 s per service)
  - real failures that were plain are coloured: failed config dumps, run_timed
    failures, missing dns_proxy binaries

* Fix(install): fresh-install review: no reload of a stopped core, one MySQL and core install. [Hiddify-Official]

  - hiddify-core run.sh: reload-or-restart (a fresh install logged "hiddify-core.service
    is not active, cannot reload"), no reload right after a restart onto a new binary,
    the dead "ignoring hiddify-core test" branch removed
  - hiddify-core install.sh: download again when the version is recorded but the
    binary is missing (tar ran without an archive and failed on every install)
  - scripts/install.sh: MySQL is retried only when its parallel step failed; the core
    installed before the configs only runs in step 3 (it was installed twice)
  - services/panel/install.sh: data/backup is handed to the panel too, with data/cert
  - package_manager.sh: the installed version is looked up by the full package name;
    the empty "Entry:" line is gone

* Fix(install): hand data/cert to the panel before its first run on a fresh install. [Hiddify-Official]

  The install starts by making data/cert, but on a fresh install the hiddify-panel
  user does not exist yet, so the directory stays root's. The panel's first run
  (services/panel/run.sh) then logs "certificates: <host>: can not write its files
  (Permission denied)" for every domain until a later step fixes the owner.

* Merge pull request #5763 from Hiddify-Official/fix/install-rerun-on-boot. [Hiddify]

  fix(install): reboot/update no longer kill redis/MySQL or wipe data

* Fix(install): a re-run on a working server (every boot and update) disturbs nothing. [Hiddify-Official]

  Hiddify runs the whole install on every boot (cron @reboot) and update. Review for
  steps that hurt a server that already works:
  - hiddify_installer.sh: never rm -rf /opt/hiddify-manager when data/ is in it (an
    interrupted update wiped the database, keys and backups); the hiddify-server
    layout moves /opt/hiddify-server, not /opt/hiddify-config
  - common install.sh: DNS is replaced only when the system resolvers fail and
    the public resolver answers (at boot, before the network, it rewrote netplan)
  - MySQL is not stopped / kill -9 swept when it runs on its current binary, unit
    and my.cnf (it cut the start systemd was doing at boot, and every update)
  - haproxy-awslc below the minimum is upgraded (install_package skipped it)
  - WARP (usque): a working tunnel is kept; only the first account is backed up
  - dns_proxy: waits up to 30 s for the default route before binding the router
  - panel app.cfg is written aside and moved in; redis requirepass is only
    rewritten when it differs (a starting panel / redis could see them missing)
  - the speed-test file is only made when its size is wrong
  - unit_changed_since_start: one helper for haproxy, MySQL and WARP

* Fix(redis): the install no longer kill -9s Hiddify's own redis. [Hiddify-Official]

  services/redis/install.sh ran `pkill -9 redis-server` to stop the distro's redis,
  but Hiddify's redis has the same name: it was SIGKILLed on every boot (the
  @reboot install) and every update, losing what it had not saved yet (usage
  counters). Only redis-server processes outside hiddify-redis.service are killed
  now. PIDFile moves from /var/run to /run (systemd warned on every reload).

* Merge pull request #5764 from Hiddify-Official/fix/ip-default-cert. [Hiddify]

  fix(haproxy): HAProxy always has its default certificate file

* Fix(haproxy): HAProxy always has its default certificate file. [Hiddify-Official]

  The panel now names data/cert/_default/default.crt as HAProxy's default-crt (the
  certificate for clients without SNI, e.g. the panel opened by an IP). HAProxy
  does not start when that file is missing, so ensure_default_cert.sh makes a
  self-signed stand-in when it is missing or its key does not match: from
  ensure_cert_dir (install, apply, HAProxy's run.sh) and the unit's ExecStartPre.
  The panel replaces it with the real one.

* Merge pull request #5759 from Hiddify-Official/fix/dns-proxy-docker-router. [Hiddify]

  fix(dns_proxy): Slipstream starts; DNS router binds :53 in Docker

* Fix(dns_proxy): Slipstream starts, and the DNS router binds :53 in Docker. [Hiddify-Official]

  - slipstream-server exits 255 without a TLS certificate. install.sh now makes
    one self-signed pair in services/dns_proxy/slipstream/certs (generated/ is
    rewritten on every apply) and run-instance.sh passes --cert/--key.
  - Docker runs units with a python systemctl that ignores
    AmbientCapabilities=, so dnstm (User=dns_proxy) failed with
    "listen udp :53: bind: permission denied". In Docker, install.sh gives the
    binary cap_net_bind_service.
  - In Docker, a router left running after an apply kept :53 with the old
    routes and the new one failed. run.sh stops it before the restart.

* Merge pull request #5731 from Hiddify-Official/fix/install-sequential-failures. [Hiddify]

  fix(install): report failed install and update steps, no false failures

* Fix(install): no config install on top of a failed panel update; docker build stops at once. [Hiddify-Official]

  - A failed panel package update skips the config update (install.sh
    would run on a half-installed panel and print Finished before the
    panel error); the run still fails.
  - The docker branch exits at once when the panel package does not
    install, like the missing-UI check next to it.

* Fix(install): third review: run-only core refresh keeps a failed install, downloads checked. [Hiddify-Official]

  - retry_step is run_step plus clearing (it returned 0 on failure); the
    core refresh after a certificate change only runs run.sh, so it no
    longer clears a failed core install from step 3.
  - No Finished line after a failed panel update.
  - update.sh downloads the updater first (-f): a failed download is an
    error, not an empty script that succeeds; download.sh does the same
    for the installer files.
  - The docker branch of update_panel checks its uv pip install too.

* Fix(install): second review: retries, docker, the panel package and the Update button. [Hiddify-Official]

  - retry_step: a re-run that works (the MySQL retry, the configs and core
    refresh after a certificate change) clears the step's earlier failure.
  - In Docker no standalone step is counted (its entrypoint stops on any
    install error), not only the panel.
  - services/panel/install.sh: a failed uv pip install of the panel fails
    the step (the script's status was only its last command).
  - hiddify_installer.sh: a failed panel package update returns 2 too
    (release/beta never checked it); a failed config update still runs
    apply when the panel was updated, as before, and both make the run
    fail.
  - update.sh (the panel's Update button, the menu): returns the
    installer's failure instead of always Finished; the tee path keeps
    main's exit code.

* Fix(install): count failed steps right, and report a failed update. [Hiddify-Official]

  Review of the first change:
  - run_step / mark_failed / mark_ok_again: a step run on its own counts
    once, and a retry that works clears its earlier failure (the MySQL
    retry, the hiddify-core pre-install that step 3 installs again).
  - The configs step (replace_variables.sh) and the post-certificate core
    refresh count too.
  - Docker keeps starting when the panel step fails (its entrypoint stops
    on any error), as before.
  - services/panel/install.sh: the optional GeoLite downloads only warn
    (GitHub unreachable made a working panel install fail); curl -f so an
    error page is never saved as a database.
  - services/panel/run.sh: a failed init-db (migrations) fails the step
    instead of starting a broken panel.
  - hiddify_installer.sh: a failed config update returns 2 (1 still means
    nothing to update), skips the apply and the Finished line, and makes
    the run fail, so the menu and its caller see it. The docker image
    build keeps its old behaviour.

* Fix(install): a failed panel, MySQL or core step ends the install with an error. [Hiddify-Official]

  install.sh collects failed steps in FAILED_STEPS and exits 1 when there
  are any, but only the run_parallel steps were collected. The steps run
  on their own (MySQL, the panel, the first hiddify-core install) could
  fail and the install still said it finished: a panel that failed to
  install (for example its UI build killed for memory) left a blank panel
  behind a successful install.

* Merge pull request #5733 from Hiddify-Official/fix/status-log-narrow. [Hiddify]

  fix(status,restart): status.log and restart.log fit a phone screen

* Fix(restart): restart.log fits a phone screen too. [Hiddify-Official]

  The Name / Old Status / New Status table was 64 columns wide (name 30,
  old state 20, the new state right-aligned in 19), so on a phone the new
  state wrapped. Names are padded to 24, the old state by its visible
  length (the states are coloured), and the separators are 44 wide: lines
  are at most 47 columns, with the arrows in one column.

* Fix(status): status.log fits a phone screen. [Hiddify-Official]

  Each service was padded to 50 columns and its state right-aligned in
  19 more, so a line was 75 columns wide: in the panel's log viewer on a
  phone the state wrapped under the name. Names are now padded to 26 (the
  longest unit name is 22) and the separators are 44 wide.

* Merge pull request #5702 from Hiddify-Official/fix/ipv6-install-self-lock. [Hiddify]

  fix(install): a failed IPv6 check no longer turns IPv6 off for good

* Fix(install): a failed IPv6 check no longer turns IPv6 off for good. [Hiddify-Official]

  The installer turned IPv6 off on every interface when a one-second request
  to ipv6.google.com failed (a slow network, an outage during an install).
  Turning it off deletes the interfaces' IPv6 addresses, so every later
  install's check failed too and IPv6 never came back by itself: a node that
  the parent reaches only over IPv6 stayed cut off. Now only the panel's
  "IPv4 only" setting turns IPv6 off; a failed check is just a log line.

* Chore(packages): add hiddify-core version 5.9.11 for arm64 and amd64 architectures. [hiddify-com]

* Chore(packages): add hiddify-core version 5.9.9 for arm64 and amd64 architectures. [hiddify-com]

* Chore(panel): keep the v12 Shadowsocks port and fix the NekoBox download. [hiddify-com]

* Docs: README demo with the admin panel on a MacBook and the user page on an iPhone. [lymanjre]

  docs/readme-demo/make_demo.py builds docs/demo-<lang>.webp from two
  screenshots: the Admin V2 dashboard in a browser on a MacBook and the user
  page on an iPhone 6.1", with the Hiddify Manager icon (docs/readme-demo/icon.svg)
  in the dock. Right-to-left languages get a mirrored layout. The README in
  all languages now uses this picture; docs/readme-demo/README.md explains how
  to refresh it for a new release.

* Docs: refresh README in all languages. [lymanjre]

  Rewrite the README (English and every translation) for the current
  release: new feature list, fixed download links and file names,
  up-to-date install requirements and protocols, new screenshots from
  hiddify.com, a per-language tutorials banner linking to hiddify.com,
  and a working YouTube badge.

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5677 from Hiddify-Official/feat/version-commit. [Hiddify]

  feat(install): record the panel's commit and version from git

* Feat(install): record the panel's commit and version when installing it from git. [Hiddify-Official]

  The dev channel installs the panel from a fresh clone, so the installed
  package has no .git and the admin UI could only show "DEV". Write the
  clone's commit and its version to hiddifypanel/COMMIT before installing;
  the panel shows them as "DEV <version> · <short commit>". The version
  text comes from commit_version, split out of get_commit_version, so it
  is the same text the dev update check compares.

* Chore(panel): update the panel (passwords kept as salted hashes) [hiddify-com]

* Chore(panel): update the panel (passkey sign-in, send messages from the inbox) [hiddify-com]

* Chore(panel): update the panel (usage reports applied once, kept until answered) [hiddify-com]

* Chore(panel): merge the panel's dev (config health, migrations _v201 and _v202) [hiddify-com]

* Feat(warp): start WARP only after an admin accepts Cloudflare's terms. [hiddify-com]

  warp_in_use (scripts/common/utils.sh) follows the panel's rule: WARP is on and warp_tos_accepted is true. Install,
  restart and status use it, and the WARP services (wireguard, usque, sing-box) disable themselves instead of
  registering a Cloudflare account until then.

* Ci(panel): remove the Ninja i18n workflow. [hiddify-com]

* Fix(config-health): make the automatic config checks opt-in and lighter (#5672) [hiddify-com]

  Panel: the scheduled config health check is off unless an admin turns it on; it no longer starts Xray's Auto balancer
  and retries only the configs that failed.


## v14.2.0 (2026-11-06)

### Fix

* Guide the user after the owner password reset. [devnullstdout]

  hiddify-panel-cli reset-owner-password prints nothing (click discards the
  command's return value), so both 'hiddify reset-password' and the menu's
  'Press r' flow looked broken: the password really was reset, but the
  terminal showed no confirmation, no next steps, and the menu bounced
  straight back over the output.

  - scripts/hiddify: after the reset print one line of guidance plus the
    panel links, so the user can immediately sign in (empty password) and
    set a new password on the Admins page.
  - scripts/menu.sh: hold in the admin submenu after the reset
    (NEED_KEY=1) instead of instantly redrawing the main menu over the
    output, with the same one-line guidance.

### Other

* Feat(openvpn): add OpenVPN UDP and TCP (panel) [hiddify-com]

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5663 from devnullstdout/fix/reset-password-feedback. [Hiddify]

  fix: guide the user after the owner password reset

* Feat(haproxy): enhance HAProxy management with reload functionality and certificate handling. [hiddify-com]

* Feat(admins): filter the admins page by any permission. [hiddify-com]

* Feat(admins): each admin counts its users' traffic with a reset period like users. [hiddify-com]

* Fix(mieru): give Hiddify <= 5.5.5 the server IP, it fails when it cannot resolve the name. [hiddify-com]

* Fix(utils): enhance certificate validation to support IP SANs and improve hostname checks. [hiddify-com]

* Chore(packages): add hiddify-core version 5.5.5 for arm64 and amd64 architectures. [hiddify-com]

* Chore(panel): users page and bulk actions fast with thousands of users, bulk create up to 10 000. [hiddify-com]

* Fix(install): cli-progress 3.0.5 (no leftover progress window at full CPU, hiddify/cli_progress#6) [hiddify-com]

* Chore(panel): sublink fixes for xray 26.10 / hiddify-core 5.3 / mihomo 1.19.32, no https redirect loop behind a CDN on :80. [hiddify-com]

* Feat: update xray to 26.10.31, hiddify-core to 5.3.0 and telemt to 3.5.16. [hiddify-com]

  install.sh installs hiddify-core before the panel renders the configs: they are made for the installed version (hiddifycore_version), so an older binary crash-looped on the new config.

* Merge pull request #5656 from DrvpnTM/fix/docker-lock-fd-5655. [Hiddify]

  fix(docker): do not pass the caller's open files to services (#5655)

* Fix(docker): do not pass the caller's open files to services (#5655) [DR VPN | فیلتر شکن قوی]

  The systemctl shim started services with fork + execve and kept every
  inherited descriptor, so each daemon kept the 0-install.lock that
  set_lock holds during the apply. The flock was never released: hiddify
  apply and the panel's Apply Changes failed with "Another installation is
  running" until the container restarted. Close descriptors above stderr
  before the exec, as systemd does.

* Fix(install): update installation scripts for hiddify-core and mariadb-server. [hiddify-com]

  - Marked the FakeTLS Proxy task as deprecated in install.sh, indicating that hiddify-core now serves it with its own server.
  - Added a check in mysql/install.sh to abort if mariadb-server installation fails.
  - Enhanced package installation in utils.sh to handle dpkg lock issues more gracefully.
  - Restart hiddify-core service if the running binary is deleted after an update.

* Fix(haproxy): upgrade haproxy-awslc to >= 3.4.7 (#5576) [hiddify-com]

  Require a minimum patch so installs leave the 3.4.5 mux_quic crash
  (RESET_STREAM / upstream #3505) instead of treating any 3.4.x as done.

* Fix(firewall): keep per-table chain defs when saving iptables (#5649) [hiddify-com]

  Dedupe iptables-save lines within each table only so Docker's :DOCKER
  in filter and nat both survive restore on hosts that also run Docker.

* Fix(ci): build linux/arm64 docker images (#5429) [hiddify-com]

  Remove the matrix exclude that always dropped arm64 (github.ref never
  equals "tag") and raise the job timeout for QEMU cross-builds.

* Fix(docker): make i.hiddify.com/docker/{release,beta,dev} installable (#5134) [hiddify-com]

  Add common/docker-installer.sh shim, map release→latest / pull :beta/:dev,
  and rewrite compose+env so stable installs use the ghcr image without a
  local Dockerfile and keep DB/Redis URIs in sync with passwords.

* Fix(docker): pull prebuilt image for stable install (#5134) [hiddify-com]

  Compose no longer requires a local Dockerfile; the installer tags the
  ghcr image and keeps DB/Redis URIs in sync with randomized passwords.

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5651 from devnullstdout/feat/external-database. [Hiddify]

  feat: support an external MySQL/MariaDB and Redis server

* Feat: support an external MySQL/MariaDB and Redis server. [devnullstdout]

  The panel's database URI (SQLALCHEMY_DATABASE_URI) and Redis URI
  (REDIS_URI_MAIN) were already read from the environment / app.cfg, but:

  - services/panel/run.sh regenerated both URIs on every install/apply run,
    clobbering any hand-configured external server back to the local MariaDB;
  - scripts/install.sh always installed the local MariaDB and Redis services,
    so pointing the panel elsewhere still left a heavier local stack running.

  Now:

  - services/panel/run.sh resolves the URIs in three steps: env var >
    URI persisted with a HIDDIFY_EXTERNAL_* marker in app.cfg > the built-in
    local MariaDB/Redis with the durable generated passwords. The markers are
    rewritten together with the URIs, and the marker without any URI is a
    loud error instead of a silent fallback to a database that was never
    installed.
  - scripts/install.sh skips the local MySQL/Redis install when an external
    server is configured (is_panel_db_external / is_panel_redis_external in
    scripts/common/utils.sh) and prints the reason.
  - docker.env documents the external URIs and a
    docker-compose.external-db.yml drops the forced depends_on on the built-in
    containers for those who deploy with them.
  - docs/EXTERNAL_DATABASE.md covers the remote user provisioning, both
    install modes, the persistence behavior and how to go back to local.

* Enhance WARP service integration by introducing 'masque' support. Update scripts to manage 'hiddify-warp' and 'wg-quick@warp' services, add new utility functions, and implement configuration handling for 'usque'. Include installation, status, and management scripts for 'usque' service. [hiddify-com]

* Merge pull request #5644 from allanchan339/fix/panel-link-cert-check. [Hiddify]

  fix(links): verify panel link certificates with openssl, not curl

* Fix(links): verify panel link certificates with openssl, not curl. [Allan Chan]

  curl loads the whole CA bundle before sending the TLS ClientHello. On slow
  boards that takes longer than the 100ms rpxy-l4 waits for the SNI of a new
  connection, so the probe is dropped and every valid certificate is reported
  as self-signed in the 'Open your panel' summary.

  openssl s_client sends the ClientHello immediately and still verifies the
  chain and hostname, so the trusted/self-signed split is correct again.

* Update rpxy-l4 to version 0.2.5 and modify add_version.sh to accept version as an argument. [hiddify-com]

* Refactor reload.sh to improve service management: start hiddify-telegram-proxy.service if inactive, and reload instead of try-reload-or-restart for user changes. [hiddify-com]

* Update hiddify-ss-faketls.service.j2 to use decoy_domain for failover configuration. [hiddify-com]

* Enhance apply_users script to support users-only option and update related documentation. Modify reload.sh to prevent service restart when only user changes are applied. [hiddify-com]

* Add hiddify-dev skill documentation. [hiddify-com]


## v14.0.5 (2026-10-20)

### Other

* Update subproject commit reference to c7684e1. [hiddify-com]


## v14.0.4 (2026-10-20)

### Other

* Add journald and logrotate configuration to manage log sizes. [hiddify-com]

  - Introduced journald.conf to limit journal log size to 500M and individual file size to 100M.
  - Added logrotate.conf to rotate logs exceeding 100M, ensuring they do not fill the disk.
  - Updated run.sh.j2 to copy these configurations and set up a cron job for log rotation.


## v14.0.3 (2026-10-20)

### Other

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5634 from davodm/fix/warp-ipv4-only. [Hiddify]

  fix(warp): drop the IPv6 address from the WARP profile on IPv4-only hosts

* Fix(install): skip the IPv6 address probe when the kernel has IPv6 off. [davodm]

* Fix(ipv6): one IPv6 check for WARP and the firewall. [davodm]

  - Move warp_host_has_ipv6 to services/warp/utils.sh and use it in the sing-box
    WARP too: it only probed ipv6.google.com and ignored disable_ipv6=1.
  - firewall has_ipv6(): /proc/sys/net/ipv6 exists even with disable_ipv6=1, so
    ip6tables rules were still attempted on IPv4-only servers.

* Fix(warp): drop the IPv6 address from the WARP profile on IPv4-only hosts. [davodm]

  wgcf writes 'Address = 172.16.0.2/32, 2606:...' on one line; the old sed needed
  4+ hex chars right after 'Address = ' so it never matched, and wg-quick@warp
  failed with 'IPv6 is disabled on this device'. Strip only the IPv6 entry.

  Also keep the previous account when wgcf register fails (429), instead of
  ending with no account at all.

* Merge pull request #5637 from 2Grey/fix/docker-user-front-assets. [Hiddify]

  fix(docker): build and ship the user frontend

* Fix(docker): include the built user frontend in the image. [Sergey Ryazanov]

* Merge pull request #5639 from 2Grey/fix/docker-systemctl-try-reload. [Hiddify]

  fix(docker): support try-reload-or-restart in systemctl

* Fix(docker): support try-reload-or-restart in systemctl. [Sergey Ryazanov]

* Enhance installation script to support Docker mode. [hiddify-com]

* Enhance domain change handling. [hiddify-com]


## v14.0.1 (2026-10-18)

### Other

* Improve update script stability and enhance file copying mechanism. [hiddify-com]


## v14.0.0 (2026-10-18)

### New

* Add latest version of hiddify-core. [hiddify-com]

* Add wiregaurd proxy generator. [hiddify-com]

### Fix

* Dev upgrade. [hiddify-com]

* Improve version handling in hiddify_installer.sh and get_commit_version function. [hiddify-com]

* Enable logging for hiddify-core service output and errors. [hiddify-com]

* Update permissions for apply_users.sh script. [hiddify-com]

* Enhance error handling and validation in replace_variables.sh and utils.sh. [hiddify-com]

  - Added validation for current.json to ensure it contains valid domain and configuration data before applying changes.
  - Improved handling of SSL certificate removal to prevent accidental deletion when no domains are present.
  - Updated hiddify-http-api function to handle missing API path and key gracefully.
  - Introduced a temporary file mechanism in reload_all_configs to ensure safe updates to current.json.

* Update disable_all_services function to exclude 'old' directories from service disabling. [hiddify-com]

### Other

* Add experimental Docker installation documentation and update main changes. [hiddify-com]

  - Introduced a new `DOCKER.md` file detailing the experimental Docker support for Hiddify Manager, including installation instructions and runtime limitations.
  - Updated `main_changes.md` to reflect Docker support as experimental and provide quick installation commands.
  - Enhanced error handling in `install.sh` for certificate issuance during installation.
  - Updated submodule reference in `services/panel/src`.

* Refactor WARP WireGuard account management and enhance data handling. [hiddify-com]

  - Updated `ensure_warp_data_links` to prevent overwriting valid accounts with broken ones.
  - Introduced `reset_warp_wireguard_account` to manage account resets more effectively.
  - Improved error handling and account registration logic in `run.sh` and `run.sh.j2`.
  - Added a new helper function `_restart_warp_wireguard` for cleaner service management.

* Add hiddify-core package entries to packages.lock and update submodule reference in panel/src. [hiddify-com]

* Enhance service management scripts for robustness. [hiddify-com]

* Update docker-init.sh and install.sh scripts for improved UI build checks and systemctl commands. [hiddify-com]

  - Enhanced docker-init.sh to check for both admin and user UI builds, updating the warning message accordingly.
  - Modified install.sh to ensure that disabling rpcbind services does not fail if they are missing, improving script robustness.
  - Updated submodule reference in services/panel/src.

* Enhance WARP WireGuard account management in utils.sh. [hiddify-com]

* Enhance documentation and scripts for user UI integration. [hiddify-com]

  - Updated AGENTS.md to specify the location for user UI changes.
  - Revised DEVELOPMENT.md to clarify the build process for both admin and user UIs.
  - Added a new function in utils.sh for building the user UI, alongside the existing admin UI build function.
  - Modified the install_panel_from_git function to ensure it clones submodules correctly.

* Add Clash Meta installation and package management. [hiddify-com]

  - Updated .gitignore to include Clash Meta files.
  - Modified install.sh to add Clash Meta as an installation task.
  - Added package lock entries for Clash Meta binaries.
  - Created add_version.sh for managing Clash package versions.
  - Implemented install.sh for Clash Meta to handle binary downloads and setup.

* Services/hiddify-core/install.sh always exits with code 3 after a download: version is never recorded, tor is never installed. [hiddify-com]

* Firewall/utils.sh add2iptables / add2ip6tables insert the rule even when it already exists (A || B && C precedence) [hiddify-com]

* Installer hides failures: step exit codes are lost in install.sh, and update_from_github treats a failed download as a successful update. [hiddify-com]

* Restart.sh / status.sh / uninstall.sh: services/**/*.service without globstar misses nested units (telemt, warp) and wg-quick@hiddifywg. [hiddify-com]

* Service install scripts: mysql loses the "new password" flag in a subshell. [hiddify-com]

* Refactor: standardize package management commands across scripts. [hiddify-com]

  - Replaced `apt` with `apt-get` in various scripts for consistency.
  - Updated uninstall and installation scripts to ensure uniformity in package management commands.
  - Enhanced error handling and connectivity checks in the warp and xray service scripts.

* Chore: update cli-progress dependency to version 3.0.2. [hiddify-com]

* Refactor: cli progress. [hiddify-com]

* Refactor(redis): streamline log file management in installation scripts. [hiddify-com]

* Refactor: update lock file management and clean up deprecated logs. [hiddify-com]

  - Moved lock files from data directory to runtime directory at /run/hiddify/locks.
  - Removed old error lock files and logs from the data directory to streamline file management.
  - Updated scripts to reflect new lock file location and permissions.

* Refactor: update certificate management and remove deprecated nginx and acme.sh services. [hiddify-com]

  - Changed directory structure for SSL certificates from `/opt/hiddify-manager/data/ssl` to `/opt/hiddify-manager/data/cert`.
  - Updated installation scripts to handle certificate issuance directly through the panel, removing reliance on deprecated acme.sh.
  - Removed old nginx service configurations and scripts, streamlining the service management process.
  - Enhanced the handling of certificate renewals and ensured proper permissions for new directories.
  - Cleaned up legacy code and improved overall script organization.

* Fix(haproxy): replace stop/start with restart for improved service management. [hiddify-com]

* Fix(firewall): add OUTPUT chain rule for local connections in redirect_domain_ports function. [hiddify-com]

* Feat(acme.sh): add function to merge legacy account configuration and ensure data directory migration. [hiddify-com]

* Enhance panel reload on apply, Telegram Proxy installation logic and improve DNS Proxy configuration. [hiddify-com]

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5598 from allanchan339/fix/migrate-layout-stop-old-services. [Hiddify]

  fix: stop old-layout services during migration so hiddify-core can start

* Fix(status): probe hiddify-core socks port for the Global IP check. [Allan Chan]

  The server-side local socks5 listener lives in hiddify-core
  (127.0.0.1:2000, see hiddify-core/server/base/builtin_inbounds.j2;
  services/hiddify-core is installed unconditionally). xray has no server-side
  socks inbound in v13+, so with core_type=xray the Global IP check probed
  127.0.0.1:1234 where nothing listens and printed nothing.

* Fix(migrate_layout): stop old-layout services before moving their directories. [Allan Chan]

  The migration moves singbox/, hiddify-panel/, other/, ... to old/ before
  stopping their services, so the unit symlinks in /etc/systemd/system become
  dangling. After that systemctl can no longer load the old units and
  [ -e .../hiddify-singbox.service ] is false for a dangling symlink, so the
  old processes stay alive while no unit can manage them anymore.

  On a host that has not rebooted since the old layout was installed, the
  leftover hiddify-singbox process keeps 127.0.0.1:2000/2001 bound, so the new
  hiddify-core fails with "listen tcp 127.0.0.1:2000: bind: address already in
  use" and enters a Restart=always loop (systemctl shows "activating
  (auto-restart)"). The old dnstm router and panel background-tasks units are
  left orphaned the same way.

  stop_old_units() now runs before anything is moved. It walks the unit symlinks
  we own: canonical target inside the hiddify tree (including the legacy
  /opt/hiddify-server and /opt/hiddify-config install dirs) but not under
  services/, plus stale multi-user.target.wants entries for the same paths.
  They are disable --nowed while they can still be resolved and their leftover
  links are removed. readlink -m is used so already-dangling links are still
  recognized, and rename_singbox_unit() now also matches dangling symlinks.
  Features that no longer exist in the new layout stop cleanly instead of being
  left as unmanageable zombie processes; everything else is reinstalled and
  re-enabled by install.sh right after.

* Speed up apply config and remove deprecated telegram proxies. [hiddify-com]

* Refactor: update firewall service by removing old template and adding new run script. [hiddify-com]

* Remove old templates and depricate hiddify-cli. [hiddify-com]

* Merge branch 'dev' of github.com:hiddify/Hiddify-Manager into dev. [hiddify-com]

* Merge pull request #5584 from fakoor/patch-2. [Hiddify]

  Enhance docker-installer.sh to manage docker.env and build/pull

* Fix typo in docker installer script. [Al]

  Fix typo correct file name is docker.env

* Enhance docker-installer.sh to manage docker.env and build/pull. [Al]

  Added logic to create and update docker.env with random passwords for MySQL and Redis while keeping the pre-existing connection string URIs intact

* Merge pull request #5597 from hajilouali/claude/stoic-cerf-tjx5ul. [Hiddify]

  fix(dns_proxy): make DNSTT/Slipstream/MasterDNS tunnels actually start

* Fix(dns_proxy): make DNSTT/Slipstream/MasterDNS tunnels actually start. [Claude]

  Found while bringing up DNS tunnels on a 13.0.3 server; none of them
  could start with the shipped scripts.

  - installers: run each sub-installer from its own directory, so the
    binaries land where run-instance.sh looks for them (they were all
    downloaded into services/dns_proxy/).
  - installers: force the download when the binary is missing. packages.db
    lives in data/ and survives a release upgrade that replaces services/,
    so download_package kept answering "already downloaded".
  - router unit: dnstm's -C takes a config directory (<dir>/config.json),
    not the dnstm.json file, and the binary lives in services/dns_proxy/,
    not dnstt/. run.sh now renders generated/dnstm/config.json and always
    restarts the router, since dnstm only reads its routes at startup.
  - router config: work around the panel base template always emitting
    listen 127.0.0.1:53 (has_domains is set inside a Jinja loop and never
    escapes it), which made the router unreachable from outside.
  - run.sh: stop chowning generated/dns_proxy and dnstm.json to dns_proxy.
    That locked hiddify-panel out of the tree it rewrites on every dump.
    Keep hiddify-panel as owner with group dns_proxy for the tunnels.
  - run.sh: move sidecars the panel writes as <proto>/<slug> files into
    <proto>/<slug>/args (server_config.toml for masterdns), the layout the
    units read.
  - masterdns: write encrypt_key.txt from master_dns_encrypt_key, cut to
    the length DATA_ENCRYPTION_METHOD needs. The 64-char panel key is
    rejected and replaced by a random one, so clients could never match.
  - masterdns: pin the amd64 server build; amd64 pointed at the 32-bit
    X86 zip.
  - run-instance.sh: skip blank and comment lines in args.
  - instances: restart on every run so new args and keys apply.
  - dnstt unit: make the unused server.key ReadOnlyPaths optional.

* Feat: add telemt package version 3.5.14 for amd64 and arm64 architectures. [hiddify-com]

* Refactor: streamline bashrc menu management functions. [hiddify-com]

* Feat: enhance stream support and update service configuration. [hiddify-com]

* Refactor: enhance apply_users script for improved logging and service management. [hiddify-com]

  - Added logging for output and errors in apply_users.sh, directing them to apply-users.out.log and apply-users.err.log.
  - Refactored the apply_users function to streamline user config dumping and service reloading.
  - Introduced run_logged function to encapsulate logging behavior for command execution.

* Feat: update hiddify-core installation script to include Tor package management. [hiddify-com]

  - Added installation of the Tor package to the hiddify-core installation script.
  - Included a command to disable the Tor service immediately after installation.

* Refactor: streamline user permission management across scripts. [hiddify-com]

* Faster apply users. [hiddify-com]

* Move  telemt configuration to core. [hiddify-com]

* Feat: improve WireGuard profile installation and permissions management. [hiddify-com]

  - Introduced a new function to handle the installation of the WireGuard profile, ensuring proper permissions and group ownership.
  - Updated the installation script to set appropriate permissions for the WireGuard configuration file, enhancing security and compliance with AppArmor restrictions.
  - Removed redundant symlink creation in favor of direct file copying for better clarity and reliability.

* Feat: enhance IPv6 management in firewall and installation scripts. [hiddify-com]

* Refactor: update firewall script to dynamically manage public ports. [hiddify-com]

  - Removed hardcoded port allowances for WireGuard and Shadowsocks, replacing them with a dynamic approach that reads from public_ports.
  - Deprecated the old ssh_server_port setting, integrating SSH server functionality into the public_ports management.
  - Enhanced clarity and maintainability of the firewall configuration by consolidating port management logic.

* Feat: enhance run_isolated function to support waiting for active services. [hiddify-com]

  - Added a wait_if_active parameter to the run_isolated function, allowing it to wait for an active service to finish before executing the command.
  - Updated the run function to pass the new parameter when calling run_isolated.
  - Modified the apply_users command to utilize the wait_if_active feature for better command execution management.

* Change warp mtu to 1320. [hiddify-com]

* Feat: refactor firewall management and introduce domain port redirection. [hiddify-com]

  - Moved firewall-related functions to a new utility script for better organization and maintainability.
  - Added functionality to redirect domain-specific TLS and HTTP ports to standard ports (443 and 80).
  - Updated the main firewall script to utilize the new utility functions, enhancing clarity and separation of concerns.

* Feat: implement parallel task execution in installation script. [hiddify-com]

  - Added functions to manage parallel execution of installation tasks, improving efficiency during setup.
  - Introduced progress tracking for each task, providing real-time feedback on installation status.
  - Refactored existing installation steps to utilize the new parallel execution framework, enhancing overall performance.

* Feat: add port owner command to retrieve processes listening on a specified TCP port. [hiddify-com]

* Feat: enhance UI build process and memory management. [hiddify-com]

* Feat: add Node.js download and installation logic for Admin UI builds. [hiddify-com]

* Feat: add temporary swap file management for UI builds. [hiddify-com]

  - Introduced functions to create and remove a temporary swap file during the Admin UI build process to prevent out-of-memory errors on low-resource systems.
  - Updated the build process to check available memory and add swap as needed, enhancing reliability during UI builds.
  - Modified the installation script to ensure proper cleanup of temporary resources after the build.

* Feat: implement backup directory management for hiddify-panel. [hiddify-com]

  - Added a new function to ensure the backup directory for hiddify-panel is created with appropriate ownership and permissions.
  - Integrated the backup directory setup into the main backup script to prevent permission issues during backup operations.

* Feat: integrate Admin V2 UI build process into Docker setup. [hiddify-com]

  - Added a new Docker build stage for the Admin V2 UI, ensuring it is built and included in the final image without Node.js.
  - Updated .dockerignore to exclude local build artifacts and unnecessary directories.
  - Enhanced the Makefile to retain node_modules during the build process if specified.
  - Implemented checks in the installer script to ensure the Admin UI bundle is present after building the image.
  - Introduced utility functions for building the Admin UI and installing the panel from GitHub, streamlining the installation process.

* Refactor: improve SSL certificate management in replace_variables.sh. [hiddify-com]

  - Updated logic to remove certificates for domains no longer present in the panel, ensuring only valid certificates are retained.
  - Introduced handling for self-signed certificates with names longer than 64 characters.
  - Cleaned up the known domains file after processing to maintain a tidy environment.

* Feat: add certificate validation and renewal logic in cert_utils.sh. [hiddify-com]

  - Introduced functions to determine if a certificate is self-signed, covers a domain, and is current for renewal.
  - Added logic to skip renewal if the existing certificate is still valid.
  - Defined renewal timeframes for IP and domain certificates to enhance management of SSL certificates.

* Enhanced generate_warp_wireguard_config function to include temporary file handling for safer configuration updates. [hiddify-com]


## v13.0.2 (2026-09-26)

### Other

* Fix not disabling old  services. [hiddify-com]


## v13.0.0 (2026-09-26)

### New

* Multi-node, installation speed up,fix:bug. [hiddify-com]

* Add masterdns,slipstream and vaydns multidomain multi protocols. [hiddify-com]

* Add docker working. [hiddify-com]

### Fix

* Enhance nginx installation script for better distro detection. [hiddify-com]

  - Improved the logic for determining the distribution codename to prevent malformed sources.list entries on minimal images.
  - Added error handling to skip adding the nginx repository if the distro codename cannot be detected, ensuring smoother installation processes.

* Refactor TLS store synchronization in ACME scripts. [hiddify-com]

  - Replaced direct calls to hiddify-panel-cli sync-tls-store with a new sync_tls_store function for improved consistency and maintainability.
  - Updated relevant scripts to source the new utils.sh file, ensuring all necessary functions are available.
  - Enhanced the get_cert and run scripts to utilize the new synchronization method, streamlining the certificate installation process.

* Update hiddify-mysql service reference in utility functions. [hiddify-com]

  - Added hiddify-mysql to the list of services in the check_hiddify_panel function to ensure proper handling during panel checks.

* Improve MySQL installation script and utility functions. [hiddify-com]

  - Added error handling to the MySQL configuration step to abort if configuration fails.
  - Included a command to reset the status of the MariaDB service to clear any failed states.
  - Enhanced the MySQL configuration function to check for the existence of the configuration template before copying, providing a clearer error message if missing.

* Mysql. [hiddify-com]

* Update base URL for beta branch and improve post-update task handling. [hiddify-com]

* Ensure MySQL service is running in non-Docker mode. [hiddify-com]

* Enhance MySQL user setup by directly applying security measures via SQL commands. [hiddify-com]

* Ensure MySQL panel user synchronization after service restart. [hiddify-com]

* Improve port freeing logic and add wait for mysqld/mariadbd shutdown. [hiddify-com]

* Sudo issue in ubuntu 26. [hiddify-com]

* Allow 'develop' branch in download script. [hiddify-com]

* Update script. [hiddify-com]

* Installer issue rm data. [hiddify-com]

* Apply config. [hiddify-com]

* Bug. [hiddify-com]

* Name. [hiddify-com]

* Sudoer docker. [hiddify-com]

* Haproxy installation. [hiddify-com]

### Other

* Chore: update .gitignore to include additional files and directories. [hiddify-com]

  - Added 'tests', 'common/__pycache__', and '*.pyc' to .gitignore for better management of generated files and directories.
  - Ensured 'node_modules' remains ignored to prevent unnecessary clutter in the repository.

* Chore: update VSCode configuration for improved development workflow. [hiddify-com]

  - Added new debug configurations for "Debug current file" and "Admin V2 Dev: Flask (backend)".
  - Updated paths in existing configurations to reflect the new project structure.
  - Introduced new tasks for building and developing the Admin V2 frontend.
  - Enhanced settings for Python linting and formatting with Ruff integration.

* Refactor: update download and installation scripts for improved compatibility and structure. [hiddify-com]

  - Simplified the download.sh script to enhance backward compatibility with versioning.
  - Adjusted the base URL logic for downloading scripts based on branch and version.
  - Improved error handling during script downloads and execution.
  - Updated hiddify_installer.sh to accommodate changes in script locations and ensure proper installation flow.

* Chore: update docker-compose and installation scripts for improved functionality. [hiddify-com]

  - Updated docker-compose.yml to include persistent data volume and restart policy for the Hiddify Manager service.
  - Added error handling and improved installation logic in masterdns scripts to ensure proper binary management and permissions.
  - Enhanced rust-rpxy-l4 service management to enable it immediately while ensuring it only restarts when necessary, preventing connection drops.

* Feat: implement hiddify-mysql service and configuration. [hiddify-com]

  - Added a new systemd service unit for Hiddify's MariaDB, ensuring proper management and isolation of the database service.
  - Created a dedicated MySQL configuration file to handle database settings independently from the default MariaDB configuration.
  - Updated installation script to include the new service setup and ensure proper initialization of the MySQL data directory.
  - Enhanced utility functions to manage AppArmor profiles and legacy paths for improved security and compatibility.

* Chore: update subproject commit reference in panel service. [hiddify-com]

* Chore: rename services/hiddify-panel to services/panel. [hiddify-com]

  Update all references to the panel's service directory across
  scripts, CI workflows, the Makefile, .gitmodules, and editor configs
  to match.

* Use flock  for locks. [hiddify-com]

* Chore: update subproject commit reference in hiddify-panel. [hiddify-com]

* Restructure. [hiddify-com]

* Update. [hiddify-com]

* Update for more concurrent requests. [hiddify-com]

* Refactor: remove background tasks service and update hiddify-panel service configuration. [hiddify-com]

* FixL mysql. [hiddify-com]

* Chore: update configuration paths and improve data directory management for services. [hiddify-com]

* Upgrade nginx to 1.30. [hiddify-com]

* Refactor: update certificate synchronization logic in acme scripts. [hiddify-com]

* Timeout if there is an error. [hiddify-com]

* Update warp to 2.2.31. [hiddify-com]

* Refactor: improve hiddify panel restart logic and update install script. [hiddify-com]

* Working version. [hiddify-com]

* Add sync config and all proxy supports. [hiddify-com]

* Remove not needed errors. [hiddify-com]

* Revert http proxy. [hiddify-com]

* Add vless encryption, flow, insecure, http tcp none reality tcp, and much more. [hiddify-com]

* Update. [hiddify-com]

* Better docker support. [hiddify-com]

* Add reset password and admin link. [hiddify-com]

* Fix bug. [hiddify-com]

* Fix need account for letsencrypt. [hiddify-com]

* Fix install issue. [hiddify-com]

* Update. [hiddify-com]

* Early beta. [hiddify-com]

* Feat: add rust-rpxy-l4 SNI proxy support and update installation scripts. [hiddify-com]

* Update. [hiddify-com]

* Update. [hiddify-com]

* Update. [hiddify-com]


## v12.3.2 (2026-05-29)

### Other

* Update xray. [hiddify-com]


## v12.3.1 (2026-05-26)

### Fix

* Domain add issue. [hiddify-com]


## v12.3.0 (2026-04-28)

### New

* Add vaydns and update telemt. [hiddify-com]

* Add dnstt. [hiddify-com]

### Fix

* No Dockerfile when install stable version with docker. [Yusheng]

  [Installing HiddifyManager using Docker](https://hiddify.com/manager/installation-and-setup/Install-Hiddify-using-Docker/)

* Bug. [hiddify-com]

* Issue. [hiddify-com]

* Bug. [hiddify-com]

### Other

* Merge branch 'main' into dev. [hiddify-com]

* Merge pull request #5303 from yshngg/patch-1. [Hiddify]

  fix: no Dockerfile when install stable version with docker

* Merge branch 'beta' of github.com:hiddify/Hiddify-Manager into beta. [hiddify-com]

* Update vaydns. [hiddify-com]

* Update vaydns to 0.2.4. [hiddify-com]


## v12.0.0 (2026-02-21)

### New

* Accountable mtproxy. [hiddify-com]

* Update quic with the latest header. [hiddify-com]

* Add naive and mieru and update to hiddify-core. [hiddify-com]

### Fix

* Mtproxy. [hiddify-com]

* Mieru naive ssh user usage iss. [hiddify-com]

* Cert issue. [hiddify-com]

* Error in naive haproxy by disabling it. [hiddify-com]

* Reorder script for redis installation to process service management and password configuration first. [Allan Chan]

### Other

* Upgrade acme.sh. [hiddify-com]

* Temporary fix for naive. [hiddify-com]

* Sperate quic and http mode due to exception in haproxy. [hiddify-com]

* Add better support  for acme. [hiddify-com]

* Add ssh integrated uot. [hiddify-com]

* Update core. [hiddify-com]

* Merge pull request #5239 from SfMustafa/fix/acme-fallback-logic. [Hiddify]

  prevent installcert when acme issue fails

* Prevent installcert when acme issue fails. [SfMustafa]

  Previously, if acmecmd --issue failed (e.g. challenge verification error), the script still proceeded to run acme.sh --installcert.

  This caused errors like missing fullchain.cer, because the certificate was never successfully issued.

  This patch adds a simple check for the final err value after issuing the certificate (including ZeroSSL fallback). If issuing fails, the script skips installcert and falls back to generating a self-signed certificate.

  No functional changes to the success path. Only prevents invalid install attempts after failure.

* Merge pull request #5233 from Alighaemi9731/chore/bump-panel-submodule-tls-fragment-packets-latest. [Hiddify]

  chore(panel): bump submodule for TLS fragment packets support (latest base)

* Chore(panel): bump submodule for tls fragment packets support (latest base) [Ali]

* Merge pull request #5230 from SfMustafa/fix/acme-fallback-logic. [Hiddify]

  Fix double certificate issuance logic in get_cert

* Fix double certificate issuance logic in get_cert. [SfMustafa]

  Previously, the script always attempted a second certificate issuance without checking the result of the first one, which could override a successful Let's Encrypt certificate with a fallback CA.

  Now, ZeroSSL is only used as a fallback if Let's Encrypt fails and the domain is allowed. This makes the behavior deterministic and prevents unnecessary duplicate issuance attempts.

* Update singbox and xray. [hiddify-com]

* Update singbox. [hiddify-com]

* Merge pull request #5045 from moham96/fix-sysctl. [Hiddify]

  Fix sysctl

* Fix sysctl changing ip_local_port_range to range smaller than 32768 causes frequent connection problems. [Mohammad]

* Merge pull request #5159 from allanchan339/dev. [Hiddify]

* Merge pull request #5225 from SfMustafa/Fix-package-lock-bug. [Hiddify]

  Fix wgcf download duplication and update hash and Update package.lock

* Merge branch 'dev' into Fix-package-lock-bug. [Hiddify]

* Merge pull request #5222 from SfMustafa/fix-packages-lock. [Hiddify]

  Update packages.lock

* Update packages.lock. [SfMustafa]

  Updated common/packages.lock to reflect the correct package versions.
  No other files were changed.

* Merge pull request #5221 from Alighaemi9731/chore/bump-panel-submodule-ech. [Hiddify]

  chore(submodule): bump panel for ECH support

* Chore(submodule): bump panel with init_db ECH backfill fix. [Ali]

* Chore(submodule): bump panel with ECH migration fix. [Ali]

* Chore(submodule): bump panel for ECH support and UI labels. [Ali]

* Fix wgcf download duplication and update hash.Update packages.lock. [SfMustafa]

  The wgcf binary was being downloaded twice.

  Changes:
  - Removed the old wgcf download logic.
  - Added the updated wgcf binary.
  - Updated the hash to match the new wgcf version.

  This removes duplication and ensures the correct binary and checksum are used.

* Update packages.lock. [SfMustafa]

  update wgcf version and fix hash codes.


## v11.0.15 (2026-01-25)

### Fix

* Cert bug. [hiddify-com]


## v11.0.14 (2026-01-24)

### Fix

* Cert renewal, add ip cert support. [hiddify-com]


## v11.0.13 (2025-09-12)

### Other

* Update warp api with latest cf changes. [hiddify-com]


## v11.0.10 (2025-07-12)

### Fix

* Routing in singbox. [hiddify-com]


## v11.0.8 (2025-07-11)

### Other

* Make sure using py313 in all cases. [hiddify-com]


## v11.0.7 (2025-07-11)

### Other

* Update. [hiddify-com]


## v11.0.6 (2025-07-11)

### Fix

* Issue python not detected in some cases. [hiddify-com]


## v11.0.5 (2025-07-11)

### Fix

* Installer. bug. [hiddify-com]


## v11.0.4 (2025-07-11)

### Other

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Merge pull request #4999 from hiddify/dev. [Hiddify]

  update

* Update release script. [hiddify-com]


## v11.0.3 (2025-07-11)

### New

* Add singbox unified proxy. [hiddify-com]

### Other

* Update hiddify cli. [hiddify-com]

* Fix tgo installation. [hiddify-com]


## v11.0.2 (2025-07-10)

### Fix

* Download script. [hiddify-com]


## v11.0.1 (2025-07-10)

### Fix

* Temporary way for issue. [hiddify-com]

* Release installer. [hiddify-com]

### Other

* Merge branch 'main' into dev. [hiddify-com]

* Merge branch 'dev' [hiddify-com]

* Merge pull request #4998 from hiddify/beta. [Hiddify]

  10.86.0

* Merge branch 'beta' into dev. [hiddify-com]

* Merge branch 'main' into beta. [Hiddify]

* Merge pull request #4902 from tesilaaliset/tesi/fix_update. [Hiddify]

  add `clang` to dependencies

* Add `clang` to dependencies. [tesla]

* Add timeout workflow. [hiddify-com]

* Update hiddify_installer.sh. [Hiddify]

* Merge pull request #4889 from tesilaaliset/main. [Hiddify]

  downgrade the marshmallow because of api_flask is not supporting v4

* Downgrade the marshmallow because of api_flask is not supporting v4. [tesla]


## v11.0.0 (2025-07-10)

### Other

* Update dl script. [hiddify-com]


## v10.86.4 (2025-07-10)

### Fix

* Update. [hiddify-com]


## v10.86.2 (2025-07-10)

### Other

* Upgrade release installation. [hiddify-com]


## v10.86.1 (2025-07-10)

### Fix

* Timezone issue. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* Update script. [hiddify-com]

* Issue. [hiddify-com]

* Beta. [hiddify-com]

* Beta installer. [hiddify-com]

* Beta installer. [hiddify-com]

* Beta bug. [hiddify-com]

* Docker. [hiddify-com]

* Beta version. [hiddify-com]

* Fixed location. [hiddify-com]

* Docker issue, disable auto update by env variable. [hiddify-com]

* Installation bug. [hiddify-com]

* Bug. [hiddify-com]

* Systemd issue. [hiddify-com]

* Docker installation. [hiddify-com]

* Docker installation. [hiddify-com]

* Installer issue. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* Python installation multiuser. [hiddify-com]

* Bug. [hiddify-com]

* Correct timezone for Russia in script. [Tesla]

  The timezone for Russia was previously set to 'Asia/Moscow', which is incorrect.
  Updated the script to use 'Europe/Moscow' to correctly reflect the timezone.

### Other

* Add support for reality tcp remove old configs. [hiddify-com]

* Add retry for instllation. [hiddify-com]

* Refactor haproxy and xray configs. [hiddify-com]

* Add urlencode. [hiddify-com]

* Introcude to xhttp. [hiddify-com]

* Refactor haproxy. [hiddify-com]

* Update to haproxy 3.2. [hiddify-com]

* Add routing of forbidden site for warp in singbox. [hiddify-com]

* Upgrade to xray 25.6.8. [hiddify-com]

* Fix proxy status page. [hiddify-com]

* Add clang dependency. [hiddify-com]

* Update release script. [hiddify-com]

* Merge branch 'dev' into beta. [hiddify-com]

* Update release script. [hiddify-com]

* Merge pull request #4878 from tesilaaliset/fix/fix_dev_installation. [Hiddify]

  Download dev version when using dev

* Download dev version when using dev. [tesla]

* Merge pull request #4877 from tesilaaliset/fix/fix_using_313_always. [Hiddify]

  Update and using 313 for apply_config and else.

* Update and using 313 for apply_config and else. [tesla]

* Merge branch 'dev' into beta. [hiddify-com]

* Merge pull request #4873 from hiddify/dev. [Hiddify]

  10.85.0b4

* Merge pull request #4872 from hiddify/dev. [Hiddify]

  update to 10.85.0b2

* Merge pull request #4869 from tesilaaliset/update/update-docker-installation. [Hiddify]

  if it's dev or development, clone the project, build it and deploy it…

* If it's dev or development, clone the project, build it and deploy it using docker compose. else, use the default way. [tesla]

* Merge pull request #4868 from tesilaaliset/update/update_docker_image. [Hiddify]

  Update Docker image ubuntu from 22 to 24

* Update Docker image ubuntu from 22 to 24. [tesla]

* Merge pull request #4867 from tesilaaliset/fix/fix-ha-proxy-installation. [Hiddify]

  Fix installation of haproxy based on ubuntu version.

* Fix installation of haproxy based on ubuntu version. [tesla]

* Merge pull request #4866 from tesilaaliset/fix/fix-docker. [Hiddify]

  Using version 313 when we are on dev or docker

* Using version 313 when we are on dev or docker. [tesla]

* Merge pull request #4865 from tesilaaliset/fix/fix_docker. [Hiddify]

  Fixing systemctl problem

* Fix install.sh to install xray if mode is docker-install. [tesla]

* Changes: 1. copy docker.env to .env for docker-compose compatibility. 2. Do not use systemctl and run things when we are building docker image. 3. remove apply config when we are building image. [tesla]

* Fixing systemctl problem. [root]

* Merge pull request #4864 from tesilaaliset/update/update_ha_proxy. [Hiddify]

  Upgrade HAProxy from 3.0 to 3.1

* Upgrade HAProxy from 3.0 to 3.1. [root]

  - Updated installation to target HAProxy 3.1 via vbernat/haproxy-3.1 PPA

* Imporved docker installation. [hiddify-com]

* Revert changes. [hiddify-com]

* Fix bug. [hiddify-com]

* Fix bug. [hiddify-com]

* Fix bug. [hiddify-com]

* Update python to 3.13. [hiddify-com]

* Improve haproxy performance by using map. [hiddify-com]

* Improve h2 support. [hiddify-com]

* Merge pull request #4849 from tesilaaliset/fix/fix_relase_bugs. [lymanjre]

* Merge branch 'main' into fix/fix_relase_bugs. [Tesla]

* Merge pull request #4848 from tesilaaliset/fix/fix_relase_bugs. [lymanjre]

* Update. [Tesla]

* Merge branch 'main' into fix/fix_relase_bugs. [Tesla]

* Reduce workers in celery. [hiddify-com]

* Merge pull request #4842 from tesilaaliset/fix/fix_relase_bugs. [lymanjre]

* 1. **VLESS gRPC (h2-vless-grpc-new)**    ```    Migrate h2-vless-grpc-new from gRPC to XHTTP stream-up H2. [Tesla]

  Replace network: "grpc" with network: "xhttp" and update to xhttpSettings with mode: "stream-up" to address gRPC deprecation warning. Preserve Unix socket and VLESS settings. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  2. **VLESS gRPC Proxy (h2-vless-grpc-proxy)**
     ```
     Migrate h2-vless-grpc-proxy from gRPC to XHTTP stream-up H2

     Switch network: "grpc" to network: "xhttp", replace grpcSettings with xhttpSettings (mode: "stream-up"), and retain tcpSettings with acceptProxyProtocol. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  3. **VMess gRPC (h2-vmess-grpc-new)**
     ```
     Migrate h2-vmess-grpc-new from gRPC to XHTTP stream-up H2

     Update network: "grpc" to network: "xhttp", replace grpcSettings with xhttpSettings (mode: "stream-up"), and keep VMess settings intact. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  4. **VMess gRPC Proxy (h2-vmess-grpc-proxy)**
     ```
     Migrate h2-vmess-grpc-proxy from gRPC to XHTTP stream-up H2

     Change network: "grpc" to network: "xhttp", replace grpcSettings with xhttpSettings (mode: "stream-up"), and preserve tcpSettings with acceptProxyProtocol. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  ---

  5. **VLESS WS (vless-ws-new)**
     ```
     Migrate vless-ws-new from WebSocket to XHTTP stream-up H2

     Replace network: "ws" with network: "xhttp", update to xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and retain sniffing. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  6. **Trojan WS (trojan-ws-new)**
     ```
     Migrate trojan-ws-new from WebSocket to XHTTP stream-up H2

     Switch network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and keep Trojan settings. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  7. **VMess WS (vmess-ws-new)**
     ```
     Migrate vmess-ws-new from WebSocket to XHTTP stream-up H2

     Update network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and preserve VMess settings. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  8. **Shadowsocks WS (h2-ss-ws-new-proxy)**
     ```
     Migrate h2-ss-ws-new-proxy from WebSocket to XHTTP stream-up H2

     Change network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and retain Shadowsocks settings. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  9. **Trojan WS (h2-trojan-ws-new)**
     ```
     Migrate h2-trojan-ws-new from WebSocket to XHTTP stream-up H2

     Replace network: "ws" with network: "xhttp", update to xhttpSettings (mode: "stream-up"), and keep Trojan settings with Unix socket. Ref: Xray-core v24.11.21 release notes, issue #4113.
     ```

  10. **Trojan WS Proxy (h2-trojan-ws-new-proxy)**
      ```
      Migrate h2-trojan-ws-new-proxy from WebSocket to XHTTP stream-up H2

      Switch network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and preserve sniffing. Ref: Xray-core v24.11.21 release notes, issue #4113.
      ```

  11. **VLESS WS (h2-vless-ws-new)**
      ```
      Migrate h2-vless-ws-new from WebSocket to XHTTP stream-up H2

      Update network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), and retain VLESS settings with Unix socket. Ref: Xray-core v24.11.21 release notes, issue #4113.
      ```

  12. **VLESS WS Proxy (h2-vless-ws-new-proxy)**
      ```
      Migrate h2-vless-ws-new-proxy from WebSocket to XHTTP stream-up H2

      Change network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and keep sniffing. Ref: Xray-core v24.11.21 release notes, issue #4113.
      ```

  13. **VMess WS (h2-vmess-ws-new)**
      ```
      Migrate h2-vmess-ws-new from WebSocket to XHTTP stream-up H2

      Replace network: "ws" with network: "xhttp", update to xhttpSettings (mode: "stream-up"), and preserve VMess settings with Unix socket. Ref: Xray-core v24.11.21 release notes, issue #4113.
      ```

  14. **VMess WS Proxy (h2-vmess-ws-new-proxy)**
      ```
      Migrate h2-vmess-ws-new-proxy from WebSocket to XHTTP stream-up H2

      Switch network: "ws" to network: "xhttp", replace wsSettings with xhttpSettings (mode: "stream-up"), move acceptProxyProtocol to tcpSettings, and retain sniffing. Ref: Xray-core v24.11.21 release notes, issue #4113.
      ```

  ---

  - **Consistency**: Each message follows a pattern: it identifies the config, describes the migration (gRPC or WS to XHTTP), details key changes, and references the Xray-core documentation.
  - **References**: The v24.11.21 release notes and issue #4113 are cited as they discuss the deprecation of gRPC and WebSocket in favor of XHTTP, providing context for these changes.
  - **Flexibility**: If you’re using a different versioning system or need adjustments (e.g., adding ticket numbers), let me know!

* Fix trojan and h2 vless problems on rendering. [Tesla]

* Fix trojan and h2 vless problems on rendering. [Tesla]

* Merge branch 'main' into fix/fix_relase_bugs. [Tesla]

* Merge pull request #4838 from tesilaaliset/fix/fix_relase_bugs. [lymanjre]

* Update splithttp (XHTTP) configurations. and changes. [Tesla]

* Add new version for handling v2rayng and h3 and h2 working on client. [Tesla]

* Update the common to fix reality_h2 problem. [Tesla]

* Update the hiddify panel installation to install from source. [Tesla]

* Merge pull request #4803 from JeelsBoobz/patch-1. [Hiddify]

  Fix timezone typo

* Fix timezone typo. [JeelsBoobz]

* Merge pull request #4825 from tesilaaliset/fix/fix-hiddify-cli. [lymanjre]

  Fix/fix hiddify cli

* Merge branch 'main' into fix/fix-hiddify-cli. [Tesla]

* Merge pull request #4820 from tesilaaliset/fix/fix-hiddify-cli. [lymanjre]

  Update Cli run and change the usage to the config_.josn file instead …

* Merge pull request #4809 from tesilaaliset/fix_xray_reset. [lymanjre]

  Fix Haproxy configuration

* Fix Haproxy configuration. [Tesla]

* Updates. [Tesla]

* Update Cli run and change the usage to the config_.josn file instead of url due EOF JSON error. [Tesla]

* Merge pull request #4807 from tesilaaliset/fix_xray_reset. [lymanjre]

  Update and change h2 paths to the singbox

* Update and change h2 paths to the singbox. [Tesla]

* Merge pull request #4798 from tesilaaliset/fix_xray_reset. [lymanjre]

  Fix xray_reset on apply_users mode.

* Fix xray_reset on apply_users mode. [Tesla]

* Merge pull request #4797 from tesilaaliset/update_xray_25. [lymanjre]

  Update xray 25

* Update configs and replace `h2` with `xhttp` [Tesla]

* Update Packages.lock and add xray25.2.21 to it. [Tesla]

* Merge pull request #4788 from tesilaaliset/fix/fix-docker-run. [lymanjre]

* Restart services due needs. [Tesla]

* Update. [Tesla]

* Merge branch 'main' into fix/fix-docker-run. [Tesla]

* Merge pull request #4787 from tesilaaliset/fix/fix-docker-run. [lymanjre]

* Merge pull request #4786 from tesilaaliset/fix/fix-docker-run. [lymanjre]

  Use Image Tag due script use the image.

* Update docker-init. [Tesla]

* Merge branch 'main' into fix/fix-docker-run. [Tesla]

* Merge pull request #4785 from tesilaaliset/fix/fix-docker-run. [lymanjre]

  Fix/fix docker run

* Improve docker. [Tesla]

* Fix docker compose. [Tesla]

* Update Docker init. [Tesla]

* Fix app.cfg and docker installer to change passwords in the app.cfg. [Tesla]

* Remove ports 53 due systemd-reslove LISTEN on it. [Tesla]

* Update docker init no-gui. [Tesla]

* Update docker-init. [Tesla]

* Use Image Tag due script use the image. [Tesla]

* Remove Duplicate 80 port in docker compose. [Tesla]

* Fix ports. [Tesla]

* Fix network_mode for hiddify-manager. [Tesla]

* Make build. [Tesla]

* Merge pull request #4777 from tesilaaliset/fix-docker. [lymanjre]

  Fix docker

* Merge branch 'main' into fix-docker. [Tesi La]

* Merge pull request #4764 from tesilaaliset/fix/fix-docker. [lymanjre]

  Fix Docker Compose

* Fix Docker Compose port allocation issue. [Tesla]

* Merge pull request #4763 from tesilaaliset/fix/typo-in-timezone. [lymanjre]

  fix: correct timezone for Russia in script

* Update. [Tesla]

* Fix syntax error in Dockerfile. [Tesla]

* Fix typo in Dockerfile. [Tesla]

* Update Dockerfile layers. [Tesla]

* Update common intall for docker. [Tesla]

* Fix on installing redis and mysql on docker mode. [Tesla]

* Update Hiddify panel install script for docker. [Tesla]

* Update Wiregurd installation for docker. [Tesla]

* Update common/run.sh for docker. [Tesla]


## v10.80.11 (2024-12-18)

### Fix

* Nginx installation. [hiddify-com]


## v10.80.8 (2024-12-17)

### Changes

* Optimize background tasks. [hiddify-com]


## v10.80.7 (2024-12-15)

### Fix

* Conflict. [hiddify-com]


## v10.80.6 (2024-12-15)

### Fix

* Ssh libery packages. [hiddify-com]


## v10.80.3 (2024-12-15)

### New

* Speed up cert by parallel req. [hiddify-com]

* Use warp when needed with ssh protocol. [hiddify-com]

* Speedup rendering configs. [hiddify-com]

### Fix

* Bug. [hiddify-com]

* Jinja issue. [hiddify-com]

### Other

* Remove useless configs. [hiddify-com]

* More consistant check of installation hiddify panel. [hiddify-com]

* Speed up installation. [hiddify-com]


## v10.80.2 (2024-12-15)

### Changes

* Considering latest change in xray in routing. [hiddify-com]

### Other

* Make status and restart in parallel with hirarchy. [hiddify-com]

* Remove redundent. [hiddify-com]


## v10.80.1 (2024-12-15)

### New

* Update to python 3.12. [hiddify-com]

* Add docker install version. [hiddify-com]

* Add docker-init for creating default folders. [hiddify-com]

* Show status in docekr. [hiddify-com]

* Add docker build. [hiddify-com]

* Add docker. [hiddify-com]

* Add background task handler. [hiddify-com]

* Update xray apis. [hiddify-com]

* Add reset owner password button in admin menu. [hiddify-com]

* Reduce the installation permission. [hiddify-com]

* Add seperate REDIS config for main and ssh usage. [hiddify-com]

* Add host key from env variable, make consistent between differnet servers. [hiddify-com]

* Generate xray configs in apply config to fix xray crash cold start. [hiddify-com]

### Changes

* Add install to the menu. [hiddify-com]

* Set hiddify cli permission. [hiddify-com]

### Fix

* Issue in incomplete installation. [hiddify-com]

* New nginx installation. [hiddify-com]

* File name issue. [hiddify-com]

* Mariadb installation. [hiddify-com]

* Docker installer. [hiddify-com]

* Installation progress issue. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* Mysql host. [hiddify-com]

* Bug. [hiddify-com]

* Singbox and nginx common data. [hiddify-com]

* Mysql data permission. [hiddify-com]

* Permission issues. [hiddify-com]

* Ssh bug. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* Issue in other services. [hiddify-com]

* Bug. [hiddify-com]

* Permissions. [hiddify-com]

* Permissions. [hiddify-com]

* Docker taghidd. [hiddify-com]

* Reload issue in docker. [hiddify-com]

* Git-submoudle. [hiddify-com]

* Bug. [hiddify-com]

* Bugs. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* Typo. [hiddify-com]

* Warp status. [hiddify-com]

* Installation bug python missing. [hiddify-com]

* Installation. [hiddify-com]

* Wiregaurd dl signture. [hiddify-com]

* Xray arm sha1. [hiddify-com]

* Permission issues. [hiddify-com]

* Ssh libery bug. [hiddify-com]

* Ssh liberty plus. [hiddify-com]

* Bug. [hiddify-com]

* Issues and permissions. [hiddify-com]

* Key. [hiddify-com]

### Other

* Update. [hiddify-com]

* Set installed version for all packages. [hiddify-com]

* Only set installed version if instation success. [hiddify-com]

* Fix. [hiddify-com]

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Merge pull request #4603 from kursataktas/hiddify-manager-guru. [Hiddify]

  Introducing Hiddify-Manager Guru on Gurubase.io

* Fix guru badge. [Kursat Aktas]

* Introducing Hiddify-Manager Guru on Gurubase.io. [Kursat Aktas]

* Speed up installation process. [hiddify-com]

* Update. [hiddify-com]

* Update to latest version of nginx. [hiddify-com]

* Refactor package manager, add .lock to a specific version. [hiddify-com]

* Bump panel. [hiddify-com]

* Revert python to 3.10. [hiddify-com]

* Rename splithttp to xhttp. [hiddify-com]

* Reduce the docker size. [hiddify-com]

* Add port range for supporting other protocols. [hiddify-com]

* Update. [hiddify-com]

* Exclude arm build in dev. [hiddify-com]

* Update dependecy. [hiddify-com]

* Update. [hiddify-com]

* Start background tasks. [hiddify-com]

* Improve docker. [hiddify-com]

* Bring mariadb to the local folder. [hiddify-com]

* Sepeate panel installation and run. [hiddify-com]

* Update to xray 24.11.11. [hiddify-com]

* Change to xhttp. [hiddify-com]

* Better prop. [hiddify-com]

* Update README.md. [Hiddify]

* Change permission of all data to 600. [hiddify-com]

* Use https download link. [hiddify-com]

* Check hash during download for more security. [hiddify-com]

* Update CONTRIBUTING.md. [lymanjre]

* Update CONTRIBUTING.md. [lymanjre]

* Update CONTRIBUTING.md. [Hiddify]

* Update README.md. [Hiddify]


## v10.70.5 (2024-08-15)

### New

* Add custom version installer UI. [hiddify-com]

### Fix

* Custom version installer. [hiddify-com]

### Other

* Use pypi for version dialog. [hiddify-com]


## v10.70.1 (2024-07-30)

### Fix

* Changing default os python version. [hiddify-com]

* Haproxy installation bug. [hiddify-com]

### Other

* Use: domain socket instead of port in splithttp. [hiddify-com]


## v10.70.0 (2024-07-29)

### New

* Add custom url test. [hiddify-com]

* Add quic support for splithttp and panel. [hiddify-com]

* Some optimization and add splithttp. [hiddify-com]

### Fix

* Fakesni bugs. [hiddify-com]

* Singbox bug. [hiddify-com]

* Cert bugs. [hiddify-com]

* Firewall for quic. [hiddify-com]

* Haproxy ss bug. [hiddify-com]

* Bug. [hiddify-com]

* Ssh error bug. [hiddify-com]

* Cert issue first install. [hiddify-com]

* Bugs. [hiddify-com]

* Split http bug. [hiddify-com]

* Permission for sshd. [hiddify-com]

* Version. [hiddify-com]

* Tls bug in fake domain. [hiddify-com]

* Bug. [hiddify-com]

### Other

* Show all domain configs in cli. [hiddify-com]

* Merge branch 'haproxyv3' [hiddify-com]

* Update haproxy to v3. [hiddify-com]

* Add splithttp h2 to nginx. [hiddify-com]

* Revert using map. [hiddify-com]

* Change to map for extra performance. [hiddify-com]

* Update app.cfg. [Hiddify]

* Remove cdn from getting cert. [hiddify-com]

* Merge pull request #4287 from SATORU-FUJINUMA/main. [Hiddify]

  Add automated support for LXC containers

* Create README.fa.md. [Satoru]

* Update README.md. [Satoru]

* README.md for LXC containers. [Satoru]

* Add utils to bind container ports automatically. [SATORU-FUJINUMA]

* Fix fedora LXD installation. [SATORU-FUJINUMA]

* Add scripts to bind ports from LXC. [SATORU-FUJINUMA]

* Fix echo bug. [SATORU-FUJINUMA]

* Print admin links and TUI information. [SATORU-FUJINUMA]

* Add printing admin links. [SATORU-FUJINUMA]

* Make alma/rocky suport. [SATORU-FUJINUMA]

* Rename operation dir. [SATORU-FUJINUMA]

* Be verbose about OS detection. [Satoru]

* Add LXD setup file. [SATORU-FUJINUMA]


## v10.50.4 (2024-07-17)

### Fix

* Small bugs. [hiddify-com]


## v10.50.3 (2024-07-14)

### Fix

* Installation but. [hiddify-com]


## v10.50.2 (2024-07-14)

### Fix

* Panel version. [hiddify-com]

### Other

* Update LICENSE to GPLv3. [Hiddify]

* Update README.md. [Hiddify]

* Merge pull request #4238 from mmmray/patch-1. [Hiddify]

  Update README.md

* Update README.md. [mmmray]

  https://github.com/XTLS/Xray-core/pull/2459#issuecomment-2079547682


## v10.50.1 (2024-07-14)

### Fix

* Sing routing. [hiddify-com]


## v10.50.0 (2024-07-14)

### Fix

* Bug. [hiddify-com]

* Diasplay bug. [hiddify-com]

* Ipv6 cert. [hiddify-com]

* Bug. [hiddify-com]

* Ssh password auth warning bug. [hiddify-com]

* Singbox routing issue. [hiddify-com]

* Custom version installer. [hiddify-com]

* Custom version installer. [hiddify-com]

* Wireguard enable/disable users. [hiddify-com]

### Other

* Force installation in venv. [hiddify-com]

* Allow host to be empty. [hiddify-com]

* Make reality and vless independently enable or disable. [hiddify-com]

* Hidding configs. [hiddify-com]

* More optimization in api communication. [hiddify-com]


## v10.30.6 (2024-07-06)

### Fix

* Shadowsocks firewall. [hiddify-com]

### Other

* Remove old domains from crts. [hiddify-com]


## v10.30.5 (2024-07-03)

### Other

* Chg hiddify-panel user shell to bash. [hiddify-com]


## v10.30.4 (2024-07-02)

### Fix

* Bug. [hiddify-com]


## v10.30.3 (2024-07-02)

### Fix

* Update usage bug. [hiddify-com]


## v10.30.2 (2024-07-02)

### Fix

* Bug. [hiddify-com]


## v10.30.1 (2024-07-02)

### Fix

* Permission issue. [hiddify-com]

* Installer venv. [hiddify-com]

### Other

* Fix. [hiddify-com]

* Fix venv. [hiddify-com]


## v10.30.0 (2024-07-02)

### Changes

* Just renaming ss-faketls.service to hiddify-ss-faketls.service. [Sarina]

* Remove develop version installation option from menu.sh. [Sarina]

* Beta is venv compatible. [Sarina]

* Better ui. [Sarina]

* Run remove deprecated things bash script. [Sarina]

* Fix bug & refactor code & less logs. [Sarina]

* Refactor. [Sarina]

### Fix

* Wrong mode. [I'm Sarina Esmailzadeh Too]

* Bug related to hiddify-cli.service the hiddify-cli arguments were changed by the programmer but not announced. [Sarina]

* Fix: hide wg-quick@warp.service (warp) status ,when it's not enabled. [Sarina]

* Warp bug. [Sarina]

* Warp incorrect mode. [Sarina]

* Bug. [Sarina]

* Bug. [Sarina]

* Venv in installer script. [Sarina]

* Bugs. [Sarina]

* Loop. [hiddify-com]

* Update. [hiddify-com]

* Bugs. [Sarina]

* Run command with 'su hiddify-panel' in virtual env. [Sarina]

* Hiddify-panel service venv bug. [Sarina]

* Build hiddifypanel package from source in debug mode. [Sarina]

* Parsing jinja files  bug. [Sarina]

* Jinja parsing bug. [Sarina]

* Haproxy install check. [Sarina]

### Other

* Update. [hiddify-com]

* Update. [hiddify-com]

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Update app.cfg. [Hiddify]

* Update app.cfg. [Hiddify]

* Better panel management. [hiddify-com]

* Better purge. [hiddify-com]

* Better logging. [hiddify-com]

* Do not delete resolveconf. [hiddify-com]

* Only set custom dns config if dns is not working. [hiddify-com]

* Update xray to 1.8.16. [hiddify-com]

* Remove delay in restarting service. [hiddify-com]

* Fix first installation progress windows. [hiddify-com]

* Merge pull request #4190 from Iam54r1n4/devm10-patch-9. [Hiddify]

  Renaming ss-faketls.service to hiddify-ss-faketls.service

* Update disable.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Merge pull request #4175 from Iam54r1n4/devm10-patch7. [Hiddify]

  Fix hiddify-cli service bug

* Merge pull request #4179 from Iam54r1n4/devm10-patch-8. [Hiddify]

  Fix warp incorrect mode

* Merge pull request #4197 from Iam54r1n4/devm10-patch-10. [Hiddify]

  Remove develop version installation option from menu.sh

* Merge pull request #4202 from Iam54r1n4/patch-1. [Hiddify]

  Update CONTRIBUTING.md

* Update CONTRIBUTING.md. [I'm Sarina Esmailzadeh Too]

  This Contribution Guide must be completed. We need people to contribute.

* Merge pull request #4078 from Iam54r1n4/devm10-patch-6. [Hiddify]

  Fix venv in installer script

* Del: installer utils e.g. remove installer isolated utils. [Sarina]

* Del: unwanted change. [Sarina]

* Merge pull request #4098 from Iam54r1n4/devm10-patch-7. [Hiddify]

  Bug fixes

* Merge pull request #4077 from Iam54r1n4/devm10-patch-5. [Hiddify]

  del: useless bash scripts

* Del: useless bash scripts. [Sarina]

* Update. [hiddify-com]

* Update. [hiddify-com]

* Merge pull request #4012 from Iam54r1n4/devm10-patch-4. [Hiddify]

  Add python virtual environment

* Add: python virtual env. [Sarina]

* Update README.md. [Hiddify]

* Update cloud-init.yml. [lymanjre]


## v10.20.4 (2024-04-13)

### Fix

* Auto update bug. [hiddify-com]


## v10.20.2 (2024-04-12)

### Changes

* Code refactor. [Sarina]

### Fix

* Singbox grpc configs bug. [Sarina]

### Other

* Merge pull request #3971 from Iam54r1n4/devm10-patch-2. [Hiddify]

  Fix singbox grpc configs bug

* Update. [hiddify-com]


## v10.20.1 (2024-04-12)

### Fix

* Installation bug. [hiddify-com]

### Other

* Disable stoping services. [hiddify-com]


## v10.20.0 (2024-04-12)

### New

* Add exact status. [hiddify-com]

### Fix

* Don't set warp sites when warp isn't enable. [Sarina]

* Warp in custom(domestic) sites mode(xray) [Sarina]

* Bug. [hiddify-com]

* Upgrading issue? [hiddify-com]

* Icmp bug. [hiddify-com]

* Icmp v6 bug. [hiddify-com]

* Bug. [hiddify-com]

* Some warp issues. [hiddify-com]

* Bug. [hiddify-com]

* Error if core is not xray. [hiddify-com]

* Dispatcher configs. [Sarina]

* Shadowsocks config condition. [Sarina]

### Other

* Merge pull request #3964 from Iam54r1n4/devm10-patch-1. [Hiddify]

  Fix warp in custom(domestic) sites mode (xray)

* ? [hiddify-com]

* Disable manual config import. [hiddify-com]

* Restart mariadb to fix upgrading issue. [hiddify-com]

* Add delay for restarting cli. [hiddify-com]

* Disable panel services before updating. [hiddify-com]

* Refactor. [hiddify-com]

* Show exact service status. [hiddify-com]

* Fix. [hiddify-com]

* Update haproxy ot 2.9.7. [hiddify-com]

* Update. [hiddify-com]

* Update. [hiddify-com]

* Update. [hiddify-com]

* Re;ove 3.13. [hiddify-com]

* Update python3.13. [hiddify-com]

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Remove blinker. [hiddify-com]

* Update xray. [hiddify-com]

* Update pip. [hiddify-com]

* Update cli progrss. [hiddify-com]

* Fewer logs. [hiddify-com]

* Merge pull request #3908 from er888kh/main. [Hiddify]

  Fix various logging policies

* Explicitly set nginx error log level. [Erfan Khadem]

* Fix Xray logging policy. [Erfan Khadem]

  If `access` or `output` paths are omitted, the program sends them
  through `stdout`, which intern gets writter to the systemd journal.

* Fix default logging level. [Erfan Khadem]

* Enable OOM Killing of Xray. [Erfan Khadem]

* Merge pull request #3927 from Iam54r1n4/devm-disable-config. [Hiddify]

  Disable unwanted configs

* Add: disable configs when not needed (xray) [Sarina]

* Add: disable configs when not needed (singbox) [Sarina]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]


## v10.14.0 (2024-03-25)

### Fix

* Cli. [hiddify-com]

* Mysql stop. [hiddify-com]

* Typo. [hiddify-com]

### Other

* Start mariadb if not started. [hiddify-com]

* Fix hiddify-cli. [hiddify-com]

* Merge pull request #3872 from cr4zyfish/patch-2. [Hiddify]

  Update hiddify_installer.sh

* Update hiddify_installer.sh. [cr4zyfish]

  Check OS before install (in addition to root check).


## v10.12.1 (2024-03-20)

### Other

* Merge pull request #3864 from cr4zyfish/patch-1. [Hiddify]

  Update download_install.sh

* Update download_install.sh. [cr4zyfish]

  Check OS before install


## v10.12.0 (2024-03-19)

### Changes

* Disable/enable xray dynamically. [Sarina]

* Improve. [Sarina]

* Refactor. [Sarina]

* Export hpanel essential fields by bash itself. [Sarina]

* Using current.json instead of query from db. [Sarina]

* Use environment and handle enabling/disabling services. [Sarina]

### Fix

* Ipv4 tcp kernel parameter bug. [Sarina]

### Other

* Merge pull request #3836 from Iam54r1n4/dev-patch38. [Hiddify]

  Fix disabling unwanted services in apply/install

* Refactor. [Hiddify]

* Add: read/write permission to .env file only for root. [Sarina]

* Add: install/apply environment generator. [Sarina]

* Merge pull request #3834 from Iam54r1n4/dev-patch37. [Hiddify]

  Fix ipv4 tcp kernel parameter bug

* Update hiddify cli. [hiddify-com]


## v10.11.1 (2024-03-16)

### Other

* Remove test and deprecated gost. [hiddify-com]


## v10.11.0 (2024-03-15)

### Changes

* Generate .env file in run.sh. [Sarina]

* Src to last commit. [Sarina]

* Refactor (add env file to service) [Sarina]

* More reasonable name. [Sarina]

* Make hiddify-cli a service. [Sarina]

### Fix

* Xray issue. [hiddify-com]

* Hiddify-cli nginx location. [Sarina]

* Typo. [Sarina]

### Other

* Disable logging to file. [hiddify-com]

* Merge pull request #3806 from Iam54r1n4/dev-patch35. [Hiddify]

  Refactor hiddify-cli

* Del: unused code. [Sarina]

* Merge pull request #3805 from Iam54r1n4/dev-patch35. [Hiddify]

  add hiddify cli

* Del: unused command. [Sarina]

* Del: unused things. [Sarina]

* Merge branch 'main' into dev-patch35. [Sarina]

* Del: test comment. [Sarina]

* Add: redirection. [Sarina]

* Add: config file. [Sarina]

* Chg. [Sarina]

* Add: hiddify-next-core(Hiddify Cli) [Sarina]


## v10.10.20 (2024-03-11)

### New

* Add http upgrade in xray. [hiddify-com]

### Other

* Upgrade to xray 1.8.9. [hiddify-com]

* Upgrade to singbox 1.8.8. [hiddify-com]

* Merge pull request #3781 from Iam54r1n4/patch-1. [Hiddify]

  Update status.sh

* Update status.sh. [I'm Sarina Esmailzadeh Too]


## v10.10.18 (2024-03-10)

### Changes

* Restart.sh. [Sarina]

* Warp status.sh. [Sarina]

* Restart.sh & status.sh  output. [Sarina]

* Restart.sh output. [Sarina]

* Status output format. [Sarina]

### Fix

* Restart script. [Sarina]

* Python install. [hiddify-com]

### Other

* Merge pull request #3779 from Iam54r1n4/dev-patch29. [Hiddify]

  Change restart.sh output

* Update restart.sh. [Hiddify]

* Merge pull request #3776 from Iam54r1n4/dev-patch29. [Hiddify]

  Change in restart.sh & status.sh

* Add: more services to restart script. [Sarina]

* Add: telegram service to status script. [Sarina]


## v10.10.16 (2024-03-07)

### Fix

* Bug. [hiddify-com]


## v10.10.15 (2024-03-07)

### Fix

* Saving ipv6. [hiddify-com]

* Domain longer than 64 chars. [hiddify-com]

* Cert for long domains. [hiddify-com]

* Wireguard behind firewall. [hiddify-com]

* Self signed cert of long domains. [hiddify-com]

### Other

* Update firewall. [hiddify-com]


## v10.10.14 (2024-03-07)

### Fix

* Set setting. [hiddify-com]

* Install of version 8. [hiddify-com]

### Other

* Fix zope not installed. [hiddify-com]

* Set default locale. [hiddify-com]

* Fix; disable auto update. [hiddify-com]


## v10.10.12 (2024-03-07)

### Fix

* Update from panel. [hiddify-com]

* Ssh lib link. [hiddify-com]

* Installer. [hiddify-com]


## v10.10.11 (2024-03-07)

### Fix

* Release can not be installed. [hiddify-com]

* Release. [hiddify-com]


## v10.10.10 (2024-03-07)

### New

* Add custom version installation. [hiddify-com]

* Add more security for first login. [hiddify-com]

* Add faketls. [hiddify-com]

* Add shadowsocks 2022. [hiddify-com]

* Add http upgrade transport. [hiddify-com]

* Add faketls mode. [hiddify-com]

* Add shadowsocks 2022 version. [hiddify-com]

* Add hex and base64encode to jinja. [hiddify-com]

* Force ipv4 if ipv4 enabled. [hiddify-com]

* Optimize memory usage and with more request. [hiddify]

* Add initial child support. [hiddify]

* Add wireguard. [hiddify]

* Add ansi handler. [hiddify]

* Add version to the title. [hiddify]

* Progressbar. [hiddify]

* Add progress_bar. [hiddify]

* Add qr code after update. [hiddify]

* Add upgrade linux packages message. [hiddify]

* Add last version of release and beta in make. [hiddify]

* Add upgrade to download. [hiddify]

* Update from remote. [hiddify]

* Add qr code. [hiddify]

* Add adobe to warp list. [hiddify]

* Support for warp custom sites. [hiddify]

* Show warning in case of password authentication. [hiddify]

* Add vscode path. [hiddify]

* Add debug to makefile. [hiddify]

* Add hiddify-panel source. [hiddify]

* Add grpc reality singbox. [hiddify]

* Add tuic and hysteria to jinja. [hiddify]

* Add jinja parser. [hiddify]

* Add jinja parser. [hiddify]

* Change python version to 3.11. [hiddify]

* Convert api to jinja. [hiddify]

* Add alternative certificate if is fake domain. [hiddify]

* Add rules in firewall for tuic and hysteria. [hiddify]

* Add hystriav2 and tuic. [hiddify]

### Changes

* Refactor. [Sarina]

* Better doc. [Sarina]

* Refactor. [Sarina]

* Better name. [Sarina]

* Include singbox_multiplex jinja file instead of duplicate same code in every config. [Sarina]

* Remove temporary access. [hiddify]

* Root user to hiddify-panel user for running update-usage (in crontab) [Sarina]

* Is_valid_input. [Sarina]

* Better naming. [hiddify]

* Restructure reality hysteria2 tuic port management. [hiddify]

### Fix

* Nginx 403 response (upload backup) [Sarina]

* B ug. [hiddify-com]

* Bug. [hiddify-com]

* Bug. [hiddify-com]

* No commit message. [hiddify-com]

* No commit message. [hiddify-com]

* Bug. [hiddify-com]

* Installing mysqlclient==2.2.1 with pip(upgrade pip) [Sarina]

* Ipv6 issue in tuic and hysteria. [hiddify-com]

* Refactor. [Sarina]

* Bug. [Sarina]

* Doh (google dns) tested, worked on GET|POST method. [Sarina]

* Faketls bug. [hiddify-com]

* Update bug. [hiddify-com]

* Doh. [Sarina]

* Tgo jinja. [hiddify-com]

* Erlang. [Sarina]

* Erlang mtproto proxy. [Sarina]

* Tgo telegram mtproto library. [Sarina]

* Mtprotoproxy library. [Sarina]

* Haproxy install bug. [hiddify-com]

* Bug in wireguard. [hiddify-com]

* Bug. [hiddify-com]

* Bug in view link. [hiddify-com]

* Bug. [root]

* Jinja.py. [Sarina]

* Bug in rendering configs. [Sarina]

* Netplan dir bug. [Sarina]

* Wireguard bug. [Sarina]

* Bug. [hiddify]

* Installation bug, [hiddify]

* Change ip bug. [hiddify]

* Install bug. [hiddify]

* Update bug. [hiddify]

* Update. [hiddify]

* Installer bug. [hiddify]

* Bug. [hiddify]

* Static files. [hiddify]

* Apply. [hiddify]

* Bug. [hiddify]

* Bug. [hiddify]

* Typo. [hiddify]

* Warning. [hiddify]

* Installed panel version. [hiddify]

* Issue  in update and install. [hiddify]

* Bug. [hiddify]

* Bug in wiregaurd. [hiddify]

* Progressbar. [hiddify]

* Progressbar. [hiddify]

* Bug for not exiting from new processbar. [hiddify]

* Warp_plus_code. [hiddify]

* Bug in pre-release version. [hiddify]

* Update bug. [hiddify]

* Hysteria2 server side config. [Sarina]

* Exit progress bar when it finishs. [hiddify]

* Bug in release. [hiddify]

* Make hysteria server side config dynamically from DB. [Sarina]

* Update usage bug. [hiddify]

* Update usage bug. [hiddify]

* Beta. [hiddify]

* Bug in lastversion. [hiddify]

* Bug. [hiddify]

* Bug. [hiddify]

* Update bug. [hiddify]

* Firewall. [hiddify]

* Cert bug. [hiddify]

* Acme.sh bug. [hiddify]

* Cert issue. [hiddify]

* Bug. [hiddify]

* Bug. [hiddify]

* Bug. [hiddify]

* Bug. [hiddify]

* Not finished message for updating. [hiddify]

* Version bug. [hiddify]

* Acme.sh. [hiddify]

* Cert of long and restricted domains. [hiddify]

* Update usage bug. [hiddify]

* Fix: @ [hiddify]

* Bug. [hiddify]

* Paths. [hiddify]

* Common.conf.j2. [Sarina]

* Is_domain_valid regex. [Sarina]

* Using commander.py update-usage instead of using update_usage.sh script directly. [Sarina]

* Validators. [Sarina]

* Bug. [Sarina]

* Firewall udp bug. [hiddify]

* Bug. [hiddify]

* Firewall bug. [hiddify]

* Dns server. [hiddify]

* Bug. [hiddify]

* Downgrade. [hiddify]

* Update issue. [hiddify]

* Replacement of dns with systemd. [hiddify]

* Cert bug. [hiddify]

* Bug. [hiddify]

* Bug in cert. [hiddify]

* Haproxy issues for ssl cert. [hiddify]

* Firewall issues. [hiddify]

* Haproxy first use. [hiddify]

* Panel link issue. [hiddify]

* Bug in panel links. [hiddify]

* Check. [hiddify]

* Typo. [hiddify]

* First link bug. [hiddify]

* Bugs. [hiddify]

* Better display. [hiddify]

* Dns issue. [hiddify]

* Download location. [hiddify]

* Missing. [hiddify]

* Notifs. [hiddify]

* Directory. [hiddify]

* Bug. [hiddify]

* Beta version issue. [hiddify]

* Bug. [hiddify]

* Firewall. [hiddify]

* Question on upgrade. [hiddify]

* Remove remote access. [hiddify]

* Bug. [hiddify]

* Singbox install issue. [hiddify]

* Password auth notifi issue. [hiddify]

* Warp_sites bug. [hiddify]

* Not showing global ip. [hiddify]

* Add support for fake domains. [hiddify]

* Singbox installation bug. [hiddify]

* Issues bug. [hiddify]

* First release bug. [hiddify]

* Getting cert. [hiddify]

* Issues. [hiddify]

* Bug. [hiddify]

* Certificate issue. [hiddify]

* Cfg path. [hiddify]

* Naming. [hiddify]

* Jinja issue. [hiddify]

* Bug. [hiddify]

* Make file. [hiddify]

* Bug. [hiddify]

* Bug in static files. [hiddify]

* Typo. [hiddify]

* Exit code. [hiddify]

* No-gui. [hiddify]

* Mtproxy. [hiddify]

* Bug in vscode launch. [hiddify]

* Path issue. [hiddify]

* Path issue. [hiddify]

* Comment(remove) replacement ssh_server_port in bash. [Sarina]

* Using jinja "exec" function instead of specific functions. [Sarina]

* TEMP_LINK_VALID_TIME variable in def-link.conf.j2. [Sarina]

* Common/jinja.py encoding bug. [Sarina]

* Prerelease. [hiddify]

* Naming bug. [hiddify]

* Bug. [hiddify]

* Trojan grpc. [hiddify]

* Bug. [hiddify]

* Haproxy bug. [hiddify]

* Haproxy issue. [hiddify]

* Forward. [hiddify]

* Bug. [hiddify]

* Routing. [hiddify]

* Xray multi inbounds. [hiddify]

* Reality jinja. [hiddify]

* Bug. [hiddify]

* Ssl. [hiddify]

* Bugs. [hiddify]

* Progress. [hiddify]

* Vless bug. [hiddify]

* Ssl certs. [hiddify]

* Back button. [hiddify]

* H2_vless_grpc_new.json.j2 typo (xray) [Sarina]

* Missed serviceName (xray) [Sarina]

* Missed path h2_ss_grpc_new.json.j2 (xray) [Sarina]

* Typo in dns.json.j2. [Sarina]

* Comment with "//" instead of "#" [Sarina]

* Missed path. [Sarina]

* 02_dns.json.j2 typo (xray) [Sarina]

* 02_dns.json.j2 typo. [Sarina]

* Vless_grpc_new.json.template. [Sarina]

* Common/jinja.py bug. [Sarina]

* Bug(typo) (often occurred in jinja loops) [Sarina]

* Haproxy bug. [hiddify]

* Xray won't restart after a problem. [hiddify]

* Not installed pymysql. [hiddify]

* Tpyo. [hiddify]

* Hysteria password. [hiddify]

* Bug. [hiddify]

* Missing dependencies. [hiddify]

* Bug. [hiddify]

* Quit. [hiddify]

* Firewall bugs. [hiddify]

* Install old version. [hiddify]

* Bug. [hiddify]

* Bug in update release version. [hiddify]

* Version. [hiddify]

* Downgrade. [hiddify]

* Ansii issue. [hiddify]

* Bug. [hiddify]

* Db. [hiddify]

* Install mysql. [hiddify]

* Bug. [hiddify]

* Remove remote. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Merge pull request #3720 from Iam54r1n4/dev-patch25. [Hiddify]

  Fix nginx 403 response (upload backup)

* Set package mode after installation. [hiddify-com]

* Disable download youtube. [hiddify-com]

* Fix. [hiddify-com]

* Update. [hiddify-com]

* Add version to paramers. [hiddify-com]

* New add version var. [hiddify-com]

* Depracted old release method. [hiddify-com]

* Update README.md. [Hiddify]

* Update displaying install situation. [hiddify-com]

* Add more secutiry. [hiddify-com]

* Merge pull request #3642 from miladtavakoli/main. [Hiddify]

  Add ookla-speedtest  Warp

* Update 03_routing.json.j2. [Milad Tavakoli]

  Add "ookla-speedtest" to warp outbound

* Add jq to the installation. [hiddify-com]

* Merge pull request #3630 from Iam54r1n4/fix-pip. [Hiddify]

  Fix installing mysqlclient==2.2.1 with pip(upgrade pip)

* Make apply config quicker. [hiddify-com]

* Merge pull request #3618 from Iam54r1n4/wg-usage-command. [Hiddify]

  add: wireguard update usage command

* Add: wireguard update usage command. [Sarina]

* Merge pull request #3616 from Iam54r1n4/fix-doh2. [Hiddify]

  fix: doh (google dns)

* Merge branch 'main' of github.com:hiddify/Hiddify-Manager. [hiddify-com]

* Merge pull request #3613 from Iam54r1n4/fix-doh. [Hiddify]

  Fix doh

* Update common.conf.j2. [Hiddify]

* Remove depracted options. [hiddify-com]

* Remove old shadowtls and use singbox shadowtls. [hiddify-com]

* Reload haproxy after getting certs. [hiddify-com]

* Use let's encrypt first and zerossl as fallback. [hiddify-com]

* Remove old files before applying variables. [hiddify-com]

* Speedup installing multiple packages. [hiddify-com]

* Merge pull request #3611 from Iam54r1n4/fix-mtproxy. [Hiddify]

  fix: erlang

* Remove unneccasry check. [hiddify]

* Merge pull request #3583 from Iam54r1n4/fix-mtproxy. [Hiddify]

  fix: mtprotoproxy library

* Update mtg.toml.j2. [Hiddify]

* Del: telegram secret fn. [Sarina]

* Del: to_hex. [Sarina]

* Merge branch 'main' into fix-mtproxy. [I'm Sarina Esmailzadeh Too]

* Fix bugs. [hiddify-com]

* Update req. [hiddify]

* Merge branch 'main' of github.com:hiddify/Hiddify-Server. [hiddify]

* Merge pull request #3548 from Iam54r1n4/singbox-mux. [Hiddify]

  Add mux object to singbox server side config

* Refactor: multiplex config rendering. [Sarina]

* Merge branch 'singbox-mux' of github.com:Iam54r1n4/Hiddify-Server into singbox-mux. [Sarina]

* Add: singbox multiplex jinja file. [Sarina]

* Merge branch 'singbox-mux' of github.com:Iam54r1n4/Hiddify-Server into HEAD. [Sarina]

* Add: multiplex object to singbox configs. [Sarina]

* Merge pull request #3555 from Iam54r1n4/bug-fix. [Hiddify]

  Fix netplan dir bug

* Merge pull request #3569 from Iam54r1n4/fix-wireguard. [Hiddify]

  Fix wireguard typo

* Force link in ansi. [hiddify]

* Force https. [hiddify]

* Remove flask_babelex. [hiddify]

* Speed up restarting panel. [hiddify]

* Better verify warp. [hiddify]

* Disable anssi modes after setup. [hiddify]

* Restart haproxy and nginx on install. [hiddify]

* Simpler install. [hiddify]

* Update installer. [hiddify]

* Force release via old script. [hiddify]

* Possible fix. [hiddify]

* Update. [hiddify]

* Update cli_progress. [hiddify]

* Update. [hiddify]

* Better logs. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Better log in update. [hiddify]

* Make unzip quite. [hiddify]

* Update cli_progress. [hiddify]

* Silent get. [hiddify]

* Update log. [hiddify]

* Update progress. [hiddify]

* Better handle install logs. [hiddify]

* Fewer logs. [hiddify]

* Add subtitle. [hiddify]

* Add Title. [hiddify]

* Update: progress and installation. [hiddify]

* Merge branch 'main' of github.com:hiddify/Hiddify-Server. [hiddify]

* Merge pull request #3523 from Iam54r1n4/hysteria2. [Hiddify]

* Update. [hiddify]

* Merge pull request #3519 from Iam54r1n4/hysteria2. [Hiddify]

  Make hysteria server side config dynamically from DB

* Better version management. [hiddify]

* Improve acme.sh. [hiddify]

* Optimizing cert. [hiddify]

* Update. [hiddify]

* Speedup acme.sh. [hiddify]

* Install xray to subfolder. [hiddify]

* Update xray to 1.8.7 and singbox to 1.7.8. [hiddify]

* Update. [hiddify]

* Better manage panel link. [hiddify]

* Merge pull request #3489 from Iam54r1n4/main. [Hiddify]

  fix: common.conf.j2

* Merge pull request #3457 from YaoSiQian/main. [Hiddify]

  Update README_cn.md

* Update README_cn.md. [YaoSiQian]

* Merge pull request #3488 from Iam54r1n4/main. [Hiddify]

  add: new proxy path to nginx

* Update common.conf.j2. [Hiddify]

* Add: new proxy path to nginx. [Sarina]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Merge pull request #3449 from Iam54r1n4/commander. [Hiddify]

  Adding hiddify-manager/common/commander.py

* Merge branch 'hiddify:main' into commander. [I'm Sarina Esmailzadeh Too]

* Update README.md. [lymanjre]

* Update LICENSE.md. [lymanjre]

* Rename LICENSE to LICENSE.md. [lymanjre]

* Update LICENSE. [lymanjre]

* Update LICENSE. [lymanjre]

* Update LICENSE. [lymanjre]

* Refactor: using assert instead of raise. [Sarina]

* Refactor: commander.py. [Sarina]

* Add: unit test for commander validators. [Sarina]

* Add: apply-users command (quick apply) & "--no-gui" flag. [Sarina]

* Add: command.py to sudoers. [Sarina]

* Add: shebang to scripts. [Sarina]

* Add: get-cert and update-usage commands. [Sarina]

* Del: is_valid_string function. [Sarina]

* Add: executable flag to commander.py. [Sarina]

* Refactor. [Sarina]

* Add: temporary-access command to commander.py. [Sarina]

* Add: shebang to commander.py. [Sarina]

* Merge branch 'hiddify:main' into commander. [I'm Sarina Esmailzadeh Too]

* Merge pull request #3436 from Hiiirad/patch-2. [Hiddify]

  Update install.sh

* Update install.sh. [Hirad Rasoolinejad]

  Alphabetically ordered and removed duplicate packages

* Update menu.sh. [lymanjre]

* Update menu.sh. [lymanjre]

* Even more refactor. [Sarina]

* Refactor and sanitized input and implement run commnad. [Sarina]

* Add: prototype of commander.py. [Sarina]

* Update README_cn.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update. [hiddify]

* Update README.md. [lymanjre]

* Merge pull request #3432 from alirezarm78/main. [Hiddify]

  Fix conflicts between resolvconf and systemd-resolved

* Fix conflicts between resolvconf and systemd-resolved. [Alireza Rahmani]

* Merge pull request #3428 from Hiiirad/patch-1. [Hiddify]

  Reformatted and lint jinja.py

* Reformatted and lint jinja.py. [Hirad Rasoolinejad]

* Update README_cn.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Merge pull request #3410 from leic4u/patch-3. [lymanjre]

  Update README.md

* Update README.md. [leic4u]

  fix some mistake

* Merge pull request #3409 from leic4u/patch-2. [lymanjre]

  Update README_cn.md

* Update README_cn.md. [leic4u]

  improve localized chinese language
  /en 改进本地化的中文翻译

* Update change_ip.sh. [lymanjre]

  Change directory to the location of WARP files

* Update change_ip.sh. [lymanjre]

  Change directory to the location of WARP files

* Update README_cn.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* When zerotls fail retry from letsencrypt. [hiddify]

* Better manage of upgrade. [hiddify]

* Add lock. [hiddify]

* Merge pull request #3354 from sigseg5/main. [Hiddify]

  Update translation in README_ru.md file

* Update translation in README_ru.md file. [sigseg5]

* Disable linux upgrade. [hiddify]

* Remove duplicate. [hiddify]

* Better cert. [hiddify]

* Better color. [hiddify]

* Fix download. [hiddify]

* Update download. [hiddify]

* Add direct download of beta version. [hiddify]

* Only zero ssl. [hiddify]

* Better cert management. [hiddify]

* Reload only. [hiddify]

* Fix orders. [hiddify]

* Speedup apply users. [hiddify]

* Update speed. [hiddify]

* Always register zerossl account. [hiddify]

* Better Progress. [hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Merge pull request #3335 from Iam54r1n4/ssh-warning. [Hiddify]

  Ssh warning

* Merge branch 'hiddify:main' into ssh-warning. [I'm Sarina Esmailzadeh Too]

* Feature: show warning if PasswordAuthentication is enable in ssh server. [Sarina]

* Merge pull request #3344 from leic4u/main. [Hiddify]

  Update README_cn.md

* Update README_cn.md. [leic4u]

* Update. [hiddify]

* Fix new install. [hiddify]

* Update. [hiddify]

* Remove old replace. [hiddify]

* Reload haproxy after getting cert. [hiddify]

* Update name. [hiddify]

* Update panel to use hiddify manager. [hiddify]

* Change name to hiddify-manager. [hiddify]

* Add more options. [hiddify]

* Update. [hiddify]

* Add debugger. [hiddify]

* Add auto reload to panel. [hiddify]

* Remove redundent build. [hiddify]

* Use app.cfg from deployed panel. [hiddify]

* Update panel. [hiddify]

* Update. [hiddify]

* Add build and debug config for vscode. [hiddify]

* Remove all old .template files. [hiddify]

* Merge pull request #3325 from hiddify/dependabot/submodules/hiddify-panel/src-be4b12e. [Hiddify]

  build(deps): bump hiddify-panel/src from `b2b3cf4` to `be4b12e`

* Build(deps): bump hiddify-panel/src from `b2b3cf4` to `be4b12e` [dependabot[bot]]

  Bumps [hiddify-panel/src](https://github.com/hiddify/Hiddify-Panel) from `b2b3cf4` to `be4b12e`.
  - [Release notes](https://github.com/hiddify/Hiddify-Panel/releases)
  - [Commits](https://github.com/hiddify/Hiddify-Panel/compare/b2b3cf44d3c2fd309265d9b2e67ddd59f2566040...be4b12e4d18776796e9b1516582d66b2593dbfa6)

  ---
  updated-dependencies:
  - dependency-name: hiddify-panel/src
    dependency-type: direct:production
  ...

* Merge pull request #3326 from leic4u/patch-1. [Hiddify]

  Update README_cn.md

* Merge branch 'main' into patch-1. [Hiddify]

* Merge pull request #3316 from Iam54r1n4/other-nginx-jinja. [Hiddify]

  convert other and nginx templates to jinja files

* Merge branch 'hiddify:main' into other-nginx-jinja. [I'm Sarina Esmailzadeh Too]

* Add: convert other/ templates to jinja files. [Sarina]

* Merge branch 'hiddify:main' into nginx-jinja. [I'm Sarina Esmailzadeh Too]

* Add: convert nginx/parts templates to jinja files. [Sarina]

* Add: convert nginx/conf.d templates to jinja files. [Sarina]

* Delete docs/Russian_Flag.png. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_ru.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Create README_ru.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Add Russian flag. [lymanjre]

* Update README_cn.md. [leic4u]

  Fix some unreasonable Chinese translations.

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Force python3.10 to be installed. [hiddify]

* Remove old cfg files. [hiddify]

* Remove all template files. [hiddify]

* Convert haproxy, singbox and xray reality to jinja2. [hiddify]

* Certs only for ssl domains. [hiddify]

* Install only if needed. [hiddify]

* Update jinja xray. [hiddify]

* Update. [hiddify]

* Fix pip. [hiddify]

* Merge pull request #3285 from Iam54r1n4/singbox-xray-jinja. [Hiddify]

  Using Jinja instead of Sed for making configs

* Merge branch 'hiddify:main' into singbox-xray-jinja. [I'm Sarina Esmailzadeh Too]

* Update README.md. [lymanjre]

* Update python to 3.10. [hiddify]

* This file had wrong name (had typo) [Sarina]

* Delete unwanted .template files. [Sarina]

* Modify: remove trailing comma and comments from json file after rendered with jinja (common/jinja.py) [Sarina]

* Modified: kcp_main.json.j2 (xray) [Sarina]

* Modified: http_main.json.j2 (xray) [Sarina]

* Add: tuic.json.j2 (incomplete jinja) [Sarina]

* Add: hysteria.json.j2 (incomplete jinja) [Sarina]

* Modified: better .j2 formatting (singbox) [Sarina]

* Add: xtls_main.json.j2 (xray) [Sarina]

* Add: quic_main.json.j2 (xray) [Sarina]

* Add: dispatcher_h2.json.j2 (xray) [Sarina]

* Add: dispatcher.json.j2 (xray) [Sarina]

* Add: ss4plugin.json.j2 (xray) [Sarina]

* Add: h2_vmess_ws_proxy.json.j2 (xray) [Sarina]

* Add: h2_vmess_ws_new.json.j2 (xray) [Sarina]

* Add: h2_vmess_proxy.json.j2 (xray) [Sarina]

* Add: h2_vmess_proxy.json.j2 (xray) [Sarina]

* Add: h2_vmess_grpc_proxy.json.j2 (xray) [Sarina]

* Add: h2_vmess_grpc_new.json.j2 (xray) [Sarina]

* Add: h2_vless_ws_proxy.json.j2 (xray) [Sarina]

* Add: h2_vless_ws_new.json.j2 (xray) [Sarina]

* Add: h2_vless_proxy.json.j2 (xray) [Sarina]

* Add: h2_vless_new.json.j2 (xray) [Sarina]

* Add: h2_vless_grpc_proxy.json.j2 (xray) [Sarina]

* Add: h2_vless_grpc_new.json.j2 (xray) [Sarina]

* Add: h2_trojan_ws_proxy.json.j2 (xray) [Sarina]

* Add: h2_trojan_ws_new.json.j2 (xray) [Sarina]

* Add: h2_trojan_proxy.json.j2 (xray) [Sarina]

* Add: h2_trojan_new.json.j2 (xray) [Sarina]

* Add: trojan_grpc_proxy.json.j2 (xray) [Sarina]

* Add: h2_trojan_grpc_new.json.j2 (xray) [Sarina]

* Add: h2_ss_ws_proxy.json.j2 (xray) [Sarina]

* Add: h2_ss_ws_new.json.j2 (xray) [Sarina]

* Add: h2_ss_proxy.json.j2 (xray) [Sarina]

* Add: h2_ss_grpc_proxy.json.j2 (xray) [Sarina]

* Add: h2_ss_new.json.j2 (xray) & fix: h2_ss_grpc_new.json.j2 bug (xray) [Sarina]

* Add: h2_ss_grpc_new.json.j2 (xray) [Sarina]

* Add: vmess_ws_new.json.j2 (xray) [Sarina]

* Add: vmess_new.json.j (xray) [Sarina]

* Add: vless_ws_new.json (xray) [Sarina]

* Add: vless_new.json.j2 (xray) [Sarina]

* Add: trojan_ws_new.json.j2 (xray) [Sarina]

* Add: trojan_new.json.j2 (xray) [Sarina]

* Add: ss_ws_new.json.j2 (xray) & edit: ss_new.json.j2 typo. [Sarina]

* Add: ss_new.json.j2 (xray) [Sarina]

* Add: kcp_main.json.j2 (xray) [Sarina]

* Add : http_main.json.j2 (xray) [Sarina]

* Add: 02_dns.json.j2 (xray) [Sarina]

* Add: vless_grpc_new.json.j2. [Sarina]

* Add: check the new files to see what i added. [Sarina]

* Add: vless_ws_new.json.j2. [Sarina]

* Add: vless_new.json.j2. [Sarina]

* Add: trojan_grpc_new.json.j2. [Sarina]

* Add: trojan_ws_new.json.j2. [Sarina]

* Add: ss_ws_new.json.j2. [Sarina]

* Add : 10_ss_new.json.j2. [Sarina]

* Add: jinja 02_dns.json.j2. [Sarina]

* Add idea for haproxy multifile jinja. [hiddify]

* Add: trojan jinja. [hiddify]

* Add jinja routing. [hiddify]

* Add j2 template. [hiddify]

* Add vless install. [hiddify]

* Add back button. [hiddify]

* Reset terminal after installation. [hiddify]

* Allow fake domains for hysteria and tuic. [hiddify]

* Update version. [hiddify]

* Update. [hiddify]

* If the domain doesn't have cert skip. [hiddify]

* Listen to ipv4. [hiddify]

* Update. [hiddify]

* Fix. [hiddify]

* Update. [hiddify]

* Add hystria tuic. [hiddify]

* Fix. [hiddify]

* Better update message. [hiddify]

* Update. [hiddify]

* Better versioning. [hiddify]

* Quciker installation, merge installation and apply configs. [hiddify]

* Store package mode in the database. [hiddify]

* Add both hiddify-config and hiddify-server zip file. [hiddify]

* Change hiddify-config to hiddify-server in bashrc. [hiddify]

* Create an alternative for hiddify-config and hiddify-server. [hiddify]

* Change name to hiddify-server. [hiddify]

* Create dev version. [hiddify]

* Merge branch 'before_db_change' [hiddify]

* Update menu. [hiddify]

* Fix bug. [hiddify]

* Better output. [hiddify]

* Faster develop update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Fix append update log. [hiddify]

* Fix api limit github. [hiddify]

* Update. [hiddify]

* Fix dev version. [hiddify]

* Better ui. [hiddify]

* Improve codes. [hiddify]

* Refactor update to three channel: dev/beta/release. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Merge pull request #3238 from alix1383/main. [Hiddify]

  Update 03_routing.json.template

* Update 03_routing.json.template. [Alix]

* Add no-gui updater. [hiddify]

* Merge branch 'before_db_change' [hiddify]

* Make mysql listen to localhost only. [hiddify]

* Merge branch 'before_db_change' [hiddify]

* Move resources from panel. [hiddify]

* Fux pymysql. [hiddify]

* Force update user mysql. [hiddify]

* Remove old database after upgrade. [hiddify]

* Change backend to mysql. [hiddify]


## v10.5.72 (2024-01-28)

### Fix

* Name issue in apply config. [hiddify-com]


## v10.5.71 (2024-01-25)

### Other

* Fix change ip. [hiddify]


## v10.5.69 (2024-01-25)

### Other

* Disable tui in install. [hiddify]

* Speedup restarting panel. [hiddify]


## v10.5.68 (2024-01-25)

### Changes

* Double test warp connectivity. [hiddify]


## v10.5.67 (2024-01-25)

### Other

* Update install.sh. [hiddify]


## v10.5.66 (2024-01-25)

### Other

* Disbale ansii mode after exit. [hiddify]


## v10.5.65 (2024-01-24)

### Fix

* Menu. [hiddify]


## v10.5.64 (2024-01-24)

### Other

* Update. [hiddify]


## v10.5.63 (2024-01-24)

### Fix

* Release update. [hiddify]

### Other

* Fix update bug. [hiddify]


## v10.5.62 (2024-01-24)

### Other

* New add: progress bar. [hiddify]


## v10.5.61 (2024-01-22)

### Fix

* Cert bug. [hiddify]


## v10.5.60 (2024-01-22)

### Fix

* Downgrade issue. [hiddify]


## v10.5.59 (2024-01-22)

### Fix

* Update bug. [hiddify]


## v10.5.58 (2024-01-22)

### Fix

* Bug. [hiddify]


## v10.5.57 (2024-01-22)

### Fix

* Folder bug. [hiddify]


## v10.5.56 (2024-01-22)

### Other

* Update update. [hiddify]


## v10.5.55 (2024-01-21)

### Fix

* Forbidden sites. [hiddify]

### Other

* Update updater. [hiddify]


## v10.5.54 (2024-01-10)

### Fix

* Bug in installing old version of panel. [hiddify]


## v10.5.53 (2024-01-10)

### Fix

* Update cert. [hiddify]


## v10.5.52 (2024-01-10)

### Other

* Update acme.sh. [hiddify]


## v10.5.51 (2024-01-10)

### Fix

* Bug in version. [hiddify]

### Other

* Update release version gathering. [hiddify]


## v10.5.50 (2023-11-27)

### Fix

* Dns resolved. [hiddify]


## v10.5.47 (2023-10-26)

### Fix

* Bug. [hiddify]


## v10.5.46 (2023-10-26)

### Fix

* Path. [hiddify]


## v10.5.45 (2023-10-25)

### Fix

* Release update. [hiddify]


## v10.5.44 (2023-10-25)

### Fix

* Release update. [hiddify]


## v10.5.43 (2023-10-23)

### Fix

* Cert issue. [hiddify]


## v10.5.42 (2023-10-23)

### Fix

* Download beta issue. [hiddify]

* Name issue. [hiddify]

### Other

* Fix. [hiddify]


## v10.5.41 (2023-10-19)

### Fix

* App cfg. [hiddify]


## v10.5.40 (2023-09-27)

### Fix

* Haproxy. [hiddify]


## v10.5.39 (2023-09-27)

### Fix

* Xray stopped. [hiddify]


## v10.5.38 (2023-09-15)

### Fix

* Dependency installation for next version. [hiddify]


## v10.5.37 (2023-09-13)

### Fix

* Beta upgrade from menu. [hiddify]

### Other

* Store package mode. [hiddify]

* Store package mode change. [hiddify]


## v10.5.36 (2023-09-13)

### Fix

* Downgrade xray bug. [hiddify]


## v10.5.35 (2023-09-13)

### Other

* Add beta to the menu. [hiddify]


## v10.5.34 (2023-09-13)

### Other

* Fix. [hiddify]


## v10.5.33 (2023-09-13)

### Other

* Fix. [hiddify]


## v10.5.32 (2023-09-13)

### Other

* Fix indent. [hiddify]


## v10.5.31 (2023-09-13)

### Other

* Fix. [hiddify]

* Add both hiddify-server and hiddify-config. [hiddify]


## v10.5.30 (2023-09-13)

### Other

* Temp disable changelog. [hiddify]


## v10.5.29 (2023-09-13)

### Other

* Change name of hiddify-config to hiddify-server. [hiddify]


## v10.5.28 (2023-09-13)

### Other

* Update to make it possible beta version. [hiddify]


## v10.5.27 (2023-09-12)

### Fix

* Downgrade in release version. [hiddify]

### Other

* Update. [hiddify]

* Better downgrade. [hiddify]

* Add easy downgrade to release from develop. [hiddify]


## v10.5.26 (2023-09-12)

### Fix

* Realityh2. [hiddify]


## v10.5.25 (2023-09-12)

### Fix

* Bug in reality h2. [hiddify]


## v10.5.24 (2023-09-12)

### Other

* Remove reality h2. [hiddify]


## v10.5.23 (2023-09-12)

### Fix

* Bug. [hiddify]


## v10.5.22 (2023-09-12)

### Fix

* Bug in reality h2. [hiddify]


## v10.5.21 (2023-09-12)

### New

* Add reality h2. [hiddify]


## v10.5.20 (2023-09-09)

### Fix

* Bug. [hiddify]


## v10.5.19 (2023-09-09)

### Other

* Change acme.sh mode. [hiddify]


## v10.5.18 (2023-09-09)

### Fix

* Not showing admin link. [hiddify]


## v10.5.17 (2023-09-09)

### Other

* Change host to local for acme. [hiddify]


## v10.5.16 (2023-09-09)

### Fix

* Multiple menu exit need. [hiddify]

### Other

* Speed up cert. [hiddify]


## v10.5.15 (2023-09-08)

### Fix

* Disconnection after user add. [hiddify]


## v10.5.14 (2023-09-06)

### Fix

* Buffer size. [hiddify]

### Other

* Remove port 88 and 443 from listening of xray. [hiddify]

* Restart redis on update. [hiddify]


## v10.5.13 (2023-09-04)

### Other

* Remove all listens to 0.0.0.0 except for ssh and haproxy. [hiddify]


## v10.5.12 (2023-09-02)

### Fix

* Bug. [hiddify]


## v10.5.11 (2023-09-02)

### Other

* Disable ipv6 firewall temporary. [hiddify]


## v10.5.10 (2023-09-02)

### Fix

* Version from github. [hiddify]


## v10.5.9 (2023-09-02)

### Other

* Remove duplicate entries. [hiddify]


## v10.5.8 (2023-09-02)

### New

* Add dns if failed everytime. [hiddify]

### Fix

* Ipv6 rules. [hiddify]


## v10.5.7 (2023-08-31)

### Other

* Disable install dialog. [hiddify]


## v10.5.6 (2023-08-31)

### Fix

* Nginx typo. [hiddify]


## v10.5.5 (2023-08-31)

### Other

* Speed up static file serving. [hiddify]


## v10.5.4 (2023-08-30)

### Other

* Fix status bug. [hiddify]


## v10.5.3 (2023-08-30)

### Other

* Speed up menu. [hiddify]


## v10.5.2 (2023-08-30)

### Fix

* Bug. [hiddify]


## v10.5.1 (2023-08-30)

### Other

* Better ui. [hiddify]


## v10.5.0 (2023-08-30)

### Other

* Use scraping to avoid api limit. [hiddify]


## v10.4.9 (2023-08-30)

### Other

* Add remote version only if needed. [hiddify]


## v10.4.8 (2023-08-30)

### Other

* Add package mode. [hiddify]


## v10.4.7 (2023-08-30)

### Other

* Better ui. [hiddify]


## v10.4.6 (2023-08-30)

### Fix

* Panel version. [hiddify]

### Other

* Bettter dispkay. [hiddify]


## v10.4.5 (2023-08-30)

### New

* Add update available in menu. [hiddify]


## v10.4.4 (2023-08-30)

### Other

* Update downgrade. [hiddify]


## v10.4.3 (2023-08-30)

### Other

* Fix shortlink bug. [hiddify]


## v10.4.2 (2023-08-30)

### Fix

* No commit message. [hiddify]

* No commit message. [hiddify]


## v10.4.1 (2023-08-30)

### Other

* Add more menu option. [hiddify]


## v10.4.0 (2023-08-29)

### Other

* Speed up only sub links by bypassing unneccasry checks. [hiddify]


## v10.3.9 (2023-08-29)

### New

* Add quick panel link. [hiddify]


## v10.3.8 (2023-08-29)

### Fix

* Menu. [hiddify]


## v10.3.7 (2023-08-29)

### Other

* Fix update issue. [hiddify]


## v10.3.6 (2023-08-29)

### Fix

* Tpum. [hiddify]


## v10.3.5 (2023-08-29)

### Fix

* Tput: unknown terminal "unknown" [hiddify]


## v10.3.4 (2023-08-29)

### Other

* Forcing warp installation for all. [hiddify]


## v10.3.3 (2023-08-29)

### Fix

* Wrap open local. [hiddify]


## v10.3.2 (2023-08-29)

### Fix

* Socks. [hiddify]


## v10.3.1 (2023-08-29)

### Fix

* Ssh wrap. [hiddify]


## v10.3.0 (2023-08-29)

### Fix

* Panel present. [hiddify]


## v10.2.9 (2023-08-29)

### Other

* Update apply configs mode. [hiddify]


## v10.2.8 (2023-08-29)

### Other

* Fixbug. [hiddify]


## v10.2.7 (2023-08-29)

### Fix

* Wireguard dns issue. [hiddify]

* Bug. [hiddify]

### Other

* Better ui. [hiddify]


## v10.2.6 (2023-08-29)

### New

* Add log in dialog. [hiddify]


## v10.2.5 (2023-08-29)

### Other

* 2fix: resolve. [hiddify]


## v10.2.4 (2023-08-29)

### Fix

* Dns. [hiddify]


## v10.2.3 (2023-08-29)

### Other

* Update xray core to 1.8.4. [hiddify]


## v10.2.2 (2023-08-29)

### Other

* Fix. [hiddify]


## v10.2.1 (2023-08-29)

### Fix

* Typo. [hiddify]


## v10.2.0 (2023-08-29)

### New

* Add progress bar for installation. [hiddify]

* Add short link support. [hiddify]

* Add alias for hiddify. [hiddify]

  you can now open menu by typing hiddify

* Add whitelist port. [hiddify]

* Update xray to v1.8.3. [hiddify]

* Add redis. [hiddify]

* Change warp to wireguard in kernel space. should speed up the warp. [hiddify]

* Enable or disable firewall for ssh-server. [hiddify]

* Add ssh-server port in firewall. [hiddify]

* Move shadowtls configs to file. [hiddify]

* Completely disable warp when is disabled. [hiddify]

* Add ssh liberty bridge. [hiddify]

* Add redis. [hiddify]

### Changes

* Better resource download. [hiddify]

* Change rdb path. [hiddify]

* Add enable ssh server. [hiddify]

* Update ssh liberty server. [hiddify]

### Fix

* Download install. [hiddify]

* Update issue. [hiddify]

* Warp issue singbox. [hiddify]

* Ipv6. [hiddify]

* Bug. [hiddify]

* Github download. [hiddify]

* Typo. [hiddify]

* Warp now works in ipv4 vps. [hiddify]

* Nginx error on dns fail. [hiddify]

* Only ipv4. [hiddify]

* Bug. [hiddify]

* Bug in ubuntu 20.04. [hiddify]

* Typo. [hiddify]

* Ssh host keys permission. [hiddify]

* Redis permissions. [hiddify]

* Typo in ssh. [hiddify]

* The permission issue  in redis. [hiddify]

* Template. [hiddify]

* Bug in redis installation. [hiddify]

### Other

* Update haproxy version. [hiddify]

* Block quic in outbound to increase the speed. [hiddify]

* Do not disable ipv6 completely. [hiddify]

* Enable ipv6 always. [hiddify]

* Fix add short link. [hiddify]

* Add warp check status. [hiddify]

* Update wgcf. [hiddify]

* Use db=1 in redis. [hiddify]

* Add ssh liberty service. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Merge pull request #3161 from randomguy-on-internet/patch-1. [Hiddify]

  fix typo

* Fix typo. [who knows?]

* Merge pull request #2455 from pobav25227/main. [Hiddify]

  please EXPOSE ing port, be a first command in Dockerfile

* EXPOSE ing port, be a first command in Dockerfile. [pobav25227]

* Update delete_issue.yml. [Hiddify]

* Update delete_issue.yml. [Hiddify]

* Create delete_issue.yml. [Hiddify]

* Update firewall. [hiddify]


## v10.1.3 (2023-06-26)

### New

* Remove cronjob by acme.sh. [hiddify]


## v10.1.2 (2023-06-24)

### Fix

* Hiddify-xray stop hook. [hiddify]


## v10.1.1 (2023-06-13)

### Fix

* Different permission in panel. [hiddify]


## v10.1.0 (2023-06-13)

### New

* Show status only for enabled services. [hiddify]

* Add download yt by warp. [hiddify]

* Use warp if youtube not working. [hiddify]

* Force python3.10. [hiddify]

* Add lock to prevent concurrent installation and update. [hiddify]

* Add lock for installation. [hiddify]

* Resolve restart.sh. [hiddify]

### Changes

* Remove daily actions. [hiddify]

### Fix

* Lock. [hiddify]

* Grpc issue with xray. [hiddify]

* Typo. [hiddify]

* Autocdn. [hiddify]

* Xray bugs. [hiddify]

### Other

* Update. [hiddify]

* Remove: daily actions. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]


## v10.0.10 (2023-05-30)

### Fix

* When domain is empty. [hiddify]


## v10.0.9 (2023-05-29)

### Fix

* Locale problem. [hiddify]

* Checking ipv6. [hiddify]


## v10.0.8 (2023-05-29)

### Fix

* Update remove configs. [hiddify]


## v10.0.7 (2023-05-29)

### Fix

* Warp. [hiddify]


## v10.0.6 (2023-05-29)

### Fix

* Warp in no ipv6. [hiddify]


## v10.0.5 (2023-05-29)

### Other

* Remove ipv6. [hiddify]


## v10.0.4 (2023-05-29)

### Fix

* Downgrade. [hiddify]


## v10.0.3 (2023-05-29)

### Fix

* Bug if not updated. [hiddify]


## v10.0.2 (2023-05-29)

### Other

* Revert firewall setting. [hiddify]


## v10.0.1 (2023-05-29)

### Fix

* Bugs. [hiddify]

* Bugs. [hiddify]

* Geolite. [hiddify]

### Other

* Fix sudo. [hiddify]


## v10.0.0 (2023-05-29)

### New

* Make hiddify with hiddify-panel user. [hiddify]

* Only ipv4 for singbox. [hiddify]

* Disable logs on haproxy. [hiddify]

* Enable tfo. [hiddify]

* Add support for singbox. [hiddify]

* Add h2 pure. [hiddify]

* Update xray protocols. [hiddify]

* Add python dev in the req. [hiddify]

* Update reality time difference to 2h. [hiddify]

* Add warp status. [hiddify]

* Update haproxy to 2.7.0. [hiddify]

* Update haproxy to version 2.4. [hiddify]

* Fix: pager. [hiddify]

* Add singbox update. [hiddify]

* Add old-xtls-domains. [hiddify]

* Remove singbox and xray test due to the memory issues. [hiddify]

* Add reality grpc. [hiddify]

* Add grpc singbox reality. [hiddify]

* Fix warp singbox. [hiddify]

* Singbox vmess 2039 get. [hiddify]

* Add tests, add warp change ip,fix bugs. [hiddify]

* Fix bugs. [hiddify]

* Update warp to singbox. [hiddify]

* Add check to haproxy. [hiddify]

* Add delay for restart service automatically. [hiddify]

* Add socks in for singbox. [hiddify]

* Add downgrade. [hiddify]

* Singbox checker. [hiddify]

* Add multi domain reality support. better haproxy. [hiddify]

* Add singbox to install. [hiddify]

* Add singbox core. [hiddify]

* Update warp list. [hiddify]

### Changes

* Port of singbox reality to 2061. [hiddify]

* Test to template. [hiddify]

### Fix

* Forced old xray domains. [hiddify]

* It. [hiddify]

* Force xray domains. [hiddify]

* Warp bug. [hiddify]

* Disable ipv6 if the server do not work with it. [hiddify]

* Warp. [hiddify]

* Typo. [hiddify]

* Typo. [hiddify]

* Vmess. [hiddify]

* Typo. [hiddify]

* Sublink only domains. [hiddify]

* Sublink domains. [hiddify]

* Xray error. [hiddify]

* Port 80 ipv6. [hiddify]

* Update. [hiddify]

* Cert issue. [hiddify]

* Color in menu. [hiddify]

* Grpc and domain. [hiddify]

* Grpc. [hiddify]

* Grpcrelity. [hiddify]

* Grpc singbox. [hiddify]

* Reality grpc. [hiddify]

* Grpc issue. [hiddify]

* Grpc. [hiddify]

* Grpc. [hiddify]

* Bug. [hiddify]

* Singbox grpc. [hiddify]

* Singbox. [hiddify]

* Vmess. [hiddify]

* Bug. [hiddify]

* Reality bug. [hiddify]

* Xray realiyt. [hiddify]

* Bugs. [hiddify]

* Test singbox. [hiddify]

* Grpc. [hiddify]

* Warp. [hiddify]

* Haproxy. [hiddify]

* Singbox. [hiddify]

* Warp. [hiddify]

* Typo. [hiddify]

### Other

* Enable tcp fast open. [hiddify]

* Merge pull request #1037 from HoMa431/main. [Hiddify]

  Update run.sh

* Update run.sh. [HoMa431]

  change firewall setting & adding ipv6 support

* Fix all protocols. [hiddify]

* Hidden errors. [hiddify]

* Only download geolite database once a day. [hiddify]

* Add timeout. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update cloud-config.template.yaml. [Hiddify]

* Update README_cn.md. [TheTraxex]

* Update README_fa.md. [TheTraxex]

* Update README_fa.md. [TheTraxex]

* Update README.md. [TheTraxex]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [TheTraxex]

* Update README.md. [TheTraxex]

* Update README.md. [TheTraxex]

* Update README.md. [TheTraxex]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Warp mode checker in xray. [hiddify]

* Remove geosite. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Delete tutorials.webp. [lymanjre]

* Force our sing-box. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Add files via upload. [lymanjre]

* Update README.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Update README.md. [lymanjre]

* Add files via upload. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Add files via upload. [lymanjre]

* Ygrpc. [hiddify]

* Fix reality grpc. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Merge pull request #1070 from WorldEndSukaSuka/main. [Hiddify]

  FIX Chinese README

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_fa.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Update README_cn.md. [末日时在做什么？有没有空？可以来拯救吗？]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Add files via upload. [Hiddify]

* Update run.sh. [Hiddify]

* Fix. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [TheTraxex]

* Update README_cn.md. [lymanjre]

* Update README_cn.md. [lymanjre]


## v9.4.3 (2023-05-06)

### New

* Fix "requests<=2.29.0" [hiddify]

* Add logo. [hiddify]

### Other

* Add: logo. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lymanjre]


## v9.4.2 (2023-05-06)

### Fix

* Warp. [hiddify]


## v9.4.1 (2023-05-06)

### Other

* Fix bug. [hiddify]


## v9.4.0 (2023-05-06)

### New

* Speedup warp on ipv6. [hiddify]

* Warp rules. [hiddify]

* Force google direct. [hiddify]

* Add dns. [hiddify]

### Other

* Bypass google and cloudflare from WARP. [hiddify]

* Add quic and h3. [hiddify]

* Merge pull request #882 from zoheirkabuli/patch-1. [Hiddify]

  add quic to sniffing for better security

* Add quic to sniffing for better security. [zoheir kabuli]

* Update README_cn.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_cn.md. [lymanjre]

* Create README_cn.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]


## v9.3.0 (2023-05-05)

### Changes

* Better  warp. [hiddify]

### Fix

* Warp enable. [hiddify]


## v9.2.0 (2023-05-05)

### New

* Add mode for warp. [hiddify]

* Add warp state. [hiddify]


## v9.1.1 (2023-05-04)

### New

* Add support for warp plus code. [hiddify]


## v9.1.0 (2023-05-04)

### New

* Warp. [hiddify]

* Add warp. [hiddify]

* Add new warp. [hiddify]

### Fix

* Warp. [hiddify]

* Typo. [hiddify]

* No commit message. [hiddify]

* Typo. [hiddify]

### Other

* Enable warp from config. [hiddify]


## v9.0.8 (2023-05-01)

### Other

* Remove: warp. [hiddify]


## v9.0.7 (2023-05-01)

### Changes

* Remove logs. [hiddify]


## v9.0.6 (2023-05-01)

### New

* Warp. [hiddify]

### Fix

* Xray logs. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Use warp team account. [hiddify]

* Add chatgpt to use cloudflare. [hiddify]

* Always use warp for forbidden sites. [hiddify]

* Always allow iranian sites too. [hiddify]

* Merge pull request #838 from randomguy-on-internet/main. [Hiddify]

  fix Issue#837

* Update install.sh. [randomguy-on-internet]

  [Issue#837](https://github.com/hiddify/hiddify-config/issues/837)

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]


## v9.0.5 (2023-04-26)

### Changes

* Disable some changes. [hiddify]


## v9.0.4 (2023-04-26)

### Other

* Disable cdn detection. [hiddify]


## v9.0.3 (2023-04-26)

### Other

* Fix. [hiddify]


## v9.0.2 (2023-04-26)

### New

* Test xray before reload. [hiddify]

* Remove netdata, update shadowtls. [hiddify]

* Better configs. [hiddify]

* Better ip. [hiddify]

* Better cert management. [hiddify]

### Fix

* Shadowtls v3. [hiddify]

* Bug with old certificates. [hiddify]

* No commit message. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Fix bug. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]


## v9.0.1 (2023-04-22)

### Fix

* Ssl. [hiddify]


## v9.0.0 (2023-04-19)

### New

* Increase max memory of panel. [hiddify]

* Add empty short id. [hiddify]

* Update 1.8.1. [hiddify]

* Reality!!!! [hiddify]

### Fix

* Reality grpc. [hiddify]

* Reality. [hiddify]

### Other

* Reality, grpc. [hiddify]


## v8.6.2 (2023-04-16)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Delete 13.png. [TheTraxex]

* Add files via upload. [TheTraxex]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [TheTraxex]

* Update README.md. [TheTraxex]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]


## v8.6.1 (2023-04-16)

### Changes

* Disable let's encrypt. [hiddify]

* Add more memory for panel. [hiddify]


## v8.6.0 (2023-04-11)

### Fix

* Python3-dev. [hiddify]


## v8.5.9 (2023-04-10)

### Other

* Fix. [hiddify]


## v8.5.8 (2023-04-10)

### Fix

* No commit message. [hiddify]

* Not stopping old hiddifypanel instances. [hiddify]


## v8.5.7 (2023-04-10)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update FUNDING.yml. [Hiddify]


## v8.5.6 (2023-04-10)

### Fix

* Unicode. [hiddify]


## v8.5.5 (2023-04-10)

### Fix

* Typo. [hiddify]


## v8.5.4 (2023-04-10)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Update usage only if previous update finish. [hiddify]


## v8.5.3 (2023-04-09)

### Other

* Uninstall netdata. [hiddify]


## v8.5.2 (2023-04-09)

### Other

* Fix acme.sh. [hiddify]

* Fix. [hiddify]

* Fix. [hiddify]

* Better fix acme.sh. [hiddify]

* Better manage cert. [hiddify]


## v8.5.1 (2023-04-09)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]


## v8.5.0 (2023-04-09)

### New

* Update fixing memory issue in panel. [hiddify]

* Force release package. [hiddify]

* Add wrap for netflix, chatgpt and google captcha. [hiddify]

### Changes

* Remove old configs. [hiddify]

### Fix

* Other. [hiddify]

* Other countries. [hiddify]

* Issue with latin-1. [hiddify]

* Blocking iran sites. [hiddify]

* Panel not restart. [hiddify]

* Remove warp. [hiddify]

* Warp not activated. [hiddify]

* Bug. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [Hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Fix restart panel after update. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [Hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README.md. [lymanjre]

* Update. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Update README_fa.md. [lymanjre]

* Optimize uwsgi. [hiddify]

* Disable wrap. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lymanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [Hiddify Official]

* Update README.md. [Hiddify Official]

* Update README.md. [Hiddify Official]


## v8.3.3 (2023-03-30)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [Hiddify]


## v8.3.2 (2023-03-30)

### New

* Add daily actions to release some memories. [hiddify]

### Changes

* Better code. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify Official]

* Update README.md. [Hiddify Official]

* Better download GeoIP. [hiddify]


## v8.3.0 (2023-03-29)

### New

* Add pre-release version update. [hiddify]


## v8.2.8 (2023-03-29)

### New

* Remove predefined asn db. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]


## v8.2.7 (2023-03-29)

### New

* Automatically update IPs. [hiddify]


## v8.2.6 (2023-03-28)

### New

* New andorid webapp youtube link. [hiddify]


## v8.2.5 (2023-03-28)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]


## v8.2.3 (2023-03-28)

### Other

* No error in haproxy if decoy server not working. [hiddify]


## v8.2.2 (2023-03-28)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]


## v8.2.1 (2023-03-28)

### New

* Add geolite database. [hiddify]


## v8.2.0 (2023-03-28)

### Fix

* Ssl cert for auto cdn ip. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]


## v8.1.3 (2023-03-28)

### Fix

* Ignoring xray test due to memory limit. [hiddify]


## v8.1.2 (2023-03-27)

### Fix

* Typo. [hiddify]

### Other

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]


## v8.1.1 (2023-03-27)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]


## v8.1.0 (2023-03-27)

### New

* Do not reload xray if there is a problem. [hiddify]

### Changes

* Check whether xray can start or not otherwise do not reset xray. [hiddify]


## v8.0.20 (2023-03-27)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]


## v8.0.19 (2023-03-27)

### Fix

* Bug. [hiddify]


## v8.0.18 (2023-03-27)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]


## v8.0.17 (2023-03-27)

### Fix

* Unzip bug. [hiddify]


## v8.0.16 (2023-03-27)

### Fix

* Download issue. [hiddify]


## v8.0.13 (2023-03-27)

### Fix

* Release. [hiddify]


## v8.0.12 (2023-03-27)

### Fix

* Workflow. [hiddify]


## v8.0.11 (2023-03-27)

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Create  README_fa.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]


## v8.0.10 (2023-03-27)

### New

* Add download assets. [hiddify]

* Download videos in background. [hiddify]

* Disable robot indexing. [hiddify]


## v8.0.8 (2023-03-21)

### New

* Add country. [hiddify]

* Remove the cn routing. [hiddify]

### Fix

* Problem with ipv6. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lumanjre]


## v8.0.7 (2023-03-20)

### New

* Download  youtube in background. [hiddify]

* Add AVX2 support for clashmeta. [hiddify]

### Fix

* Install  dialog on init. [hiddify]


## v8.0.6 (2023-03-12)

### Other

* Disable panel develop mode. [hiddify]


## v8.0.5 (2023-03-11)

### Fix

* Bug in not loading hiddify settings. [hiddify]


## v8.0.4 (2023-03-11)

### New

* Add andorid webapp videos. [hiddify]


## v8.0.1 (2023-03-11)

### New

* Force reinstall latest update on update release and update develop. [hiddify]

* Download the latest package in any case. [hiddify]

### Fix

* Hiddify-xray run after renew certificate. [hiddify]

* Acme.sh. [hiddify]


## v8.0.0 (2023-03-10)

### New

* Better uwsgi manager. [hiddify]

* Add reuse port. [hiddify]

* Uwsgi using domain socket. [hiddify]

* Domain socket for nginx. [hiddify]

* Automatic release workers if not needed. [hiddify]

* Change develop version. [hiddify]

* Add port 80 and 443 by default and resolve http proxies bug. [hiddify]

* Show finish at the end. [hiddify]

* Automatically detect ssh port and add to firewall. [hiddify]

* Add reload to xray for better reloading configs. [hiddify]

* Add reload to xray for better error checking. [hiddify]

* Add support for multiple ports. [hiddify]

### Changes

* Simplify setup proccess. [hiddify]

* Do not remove old clash-server. [hiddify]

### Fix

* Remove reuse port. [hiddify]

* Bug. [hiddify]

* H2 network. [hiddify]

* Testing nginx h2. [hiddify]

* Pre strat. [hiddify]

* Default link. [hiddify]

* First setup link. [hiddify]

* Bug in restarting xray. [hiddify]

* Incoming for the first time. [hiddify]

* Caddy. [hiddify]

* Caddy. [hiddify]

* H2. [hiddify]

* Dispatcher_h2. [hiddify]

* Trojan h2 no path. [hiddify]

* Remove haproxy to listen to ports. [hiddify]

* Bug in haproxy. [hiddify]

* Additional line. [hiddify]

* Apply config. [hiddify]

* Bug in nginx service. [hiddify]

* Revert check before restart hiddify xray. [hiddify]

* Haproxy. [hiddify]

* Xray folder. [hiddify]

* Temporary access. [hiddify]

* Bug in restart xray. [hiddify]

* Port in haproxy. [hiddify]

### Other

* Remove caddy, optimize nginx. [hiddify]

* Add http2 dispatcher. [hiddify]

* Fix. [hiddify]

* Add to caddy. [hiddify]

* Testing. [hiddify]

* Testing caddy. [hiddify]

* Fix caddyfile. [hiddify]

* Testing caddy. [hiddify]

* Testing caddy. [hiddify]

* Nothign. [hiddify]

* Better process panel. [hiddify]


## v7.5.0 (2023-03-08)

### New

* Autobackup every 6hour and before update. [hiddify]

* Backup before update. [hiddify]

* Add auto backup configs in hiddify-panel/backup. [hiddify]


## v7.4.3 (2023-03-08)

### Fix

* Nginx user not exist. [hiddify]


## v7.4.1 (2023-03-08)

### New

* Remove sniproxy. [hiddify]

### Fix

* Typo. [hiddify]


## v7.4.0 (2023-03-08)

### New

* Add default update mode. [hiddify]

* Add more options in menu. [hiddify]

### Fix

* Add check for broken installation. [hiddify]


## v7.3.0 (2023-03-08)

### New

* Show finshed only if update. [hiddify]

* Show error if imporant services not working well. [hiddify]

* Reset nginx on error. [hiddify]

* Support h2 , new path and more and more. [hiddify]

* Add tcp/ws/grpc path. [hiddify]

* Force update release or develop. [hiddify]

* Listen h2 proto by haproxy. [hiddify]

* Add custom path config to xray. [hiddify]

* Add custom vmess_path. [hiddify]

* Fix issue in faketls v2ray and check install packages when needed. [hiddify]

### Changes

* Add execute permission to all scripts. [hiddify]

* Change nginx pid file. [hiddify]

* Change nginx service to our nginx service. [hiddify]

* Change xray configs in seperate files. [hiddify]

### Fix

* Nginx loading error. [hiddify]

* Add new line to haproxy. [hiddify]

* Comment all change to haproxy. [hiddify]

* Typo. [hiddify]

* Bug in new trojan path. [hiddify]

* Bug in grpc. [hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Update README.md. [lumanjre]

* Contact link updated. [lumanjre]

* Update README.md. [lumanjre]

  change some arrangements to footer of the page


## v7.2.3 (2023-03-05)

### Fix

* Uwsgi not installed. [hiddify]


## v7.2.2 (2023-03-05)

### New

* Limit memoryusage of panel to only 200 mb. [hiddify]

* Change panel backend from gunicorn to uwsgi. [hiddify]

* Add haproxy stats. [hiddify]

### Fix

* Not stoping port 80 acme.sh. [hiddify]

* Stats relative paths. [hiddify]

### Other

* Add proxy protocol to preserve the source ip client. [hiddify]


## v7.2.1 (2023-03-05)

### Fix

* A bug in xray config. [hiddify]


## v7.2.0 (2023-03-05)

### Fix

* Bug in http proxy. [hiddify]


## v7.1.9 (2023-03-05)

### Fix

* Enable haproxy, shadowtls and clash server again for test. [hiddify]


## v7.1.8 (2023-03-05)

### New

* Add tuic: the fastest protocol you can imagine in Iran. [hiddify]

* Add shadowtls protocol support. [hiddify]

* Use haproxy backend for more security and performance. [hiddify]

### Fix

* Temporary disable haproxy, shadowtls and tuic for release. [hiddify]

* Bug in acme.sh that waits 10 minute for CA and retry. [hiddify]

* Fake password  in tuic configs. [hiddify]

* Not showing green box on update. [hiddify]

* Not showing green box in update. [hiddify]

* Fix bug when shadowtls is not enabled. [hiddify]

* Erlang telegram proxy url. [hiddify]


## v7.1.7 (2023-03-04)

### New

* Add pre-hook to kill all process in port 80. [hiddify]

* Auto restart on exit for all critical services. [hiddify]


## v7.1.6 (2023-03-03)

### Fix

* Sites with ir and cn in names not working well. [Hiddify]

### Other

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Fix bug in sites with ir in their names. [Hiddify]


## v7.1.5 (2023-03-03)

### New

* Show press q to exit. [hiddify]

### Fix

* Will not add menu  on update anymore. [hiddify]

* Menu now exit successfully. [hiddify]


## v7.1.2 (2023-03-01)

### Fix

* Need key after showing information. [hiddify]


## v7.1.1 (2023-03-01)

### New

* Better menu. [hiddify]

### Fix

* Bug in getting certificate. [hiddify]


## v7.1.0 (2023-03-01)

### New

* Add letsencrypt by default, when fail, it will use zerossl. [hiddify]

### Fix

* Name. [hiddify]

* Download and install is working now. [hiddify]


## v7.0.2 (2023-02-28)

### Fix

* Typo. [hiddify]


## v7.0.1 (2023-02-28)

### New

* Add menu to startup. [hiddify]

### Fix

* Menu permission. [hiddify]


## v7.0.0 (2023-02-28)

### New

* Remove test before release due to error. [hiddify]

* Disable auto test after each commit. [hiddify]

* Add release package. [hiddify]

* Add menu. [hiddify]

* Add release package. [hiddify]

### Other

* Add menu. [hiddify]

* Change to pip3. [hiddify]

* Fix. [hiddify]

* Do not continue if there is an error in installation. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Just for update panel. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Add files via upload. [TheTraxex]

* Create README.md. [TheTraxex]

* Update panel. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Delete styles.css. [TheTraxex]

* Delete _Sidebar.md. [TheTraxex]

* Fix gunicorn not found. [hiddify]

* Fix ipv6 cert. [hiddify]

* Update. [hiddify]

* Start hiddify. [hiddify]

* Update. [hiddify]

* Remove all port to access from outside. [hiddify]

* Fix nginx openports. [hiddify]

* Remove sni proxy shadow tls. [hiddify]

* Fix panel. [hiddify]

* Fix docker file. [hiddify]

* Fix cron not installed. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update _Sidebar.md. [TheTraxex]

* Update _Sidebar.md. [TheTraxex]

* Create _Sidebar.md. [TheTraxex]

* Create styles.css. [TheTraxex]

* Fix cron not installed. [hiddify]

* Fix. [hiddify]

* Fix nginx problem if upstream not found. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update issue templates. [Hiddify]

* Update issue templates. [Hiddify]

* Force locale to UTF-8. [hiddify]

* Add https for relay domain. [hiddify]

* Update usage. [hiddify]

* Fix typo. [hiddify]

* Add apply_users. [hiddify]

* Update usage log. [hiddify]

* Remove ipv6 in nginx. [hiddify]

* Add googlevideo.com. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* UPDATE xtls to vision only. [hiddify]

* Remove delay if ip is not matched. [hiddify]

* Set panel stable version. [hiddify]

* Fix. [hiddify]

* Update. [hiddify]

* Fix telegram tgo. [hiddify]

* Add go cache. [hiddify]

* Fix tgo. [hiddify]

* Fix background. [hiddify]

* Update. [hiddify]

* No daemon gunicorn. [hiddify]

* Update. [hiddify]

* Fix acme.sh not getting env. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Fix. [hiddify]

* Enable and disable ipv6. [hiddify]

* Fix. [hiddify]

* Disable ipv6 if not working. [hiddify]

* Fix ipv6 timeout. [hiddify]

* Fix bug. [hiddify]

* Update. [hiddify]

* Add status for all services in apply config. [hiddify]

* Update uninstall.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Rebuild server on restart. [Hiddify]

* Fix telegram proxy. [hiddify]

* Update dockerfile. [hiddify]

* Allow ports by default. [hiddify]

* Fixed folder. [hiddify]

* Update. [hiddify]

* Fix temp access. [hiddify]

* Update. [hiddify]

* Fix acme.sh. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Temp fix for oracle. [hiddify]

* Update acmepath. [hiddify]

* Update cert to acme.sh. [hiddify]

* Update funding. [hiddify]

* Change log level for less sysout. [hiddify]

* Fix links. [hiddify]

* Fix link. [hiddify]

* Fix first setup bug. [hiddify]

* Fix def link. [hiddify]

* Add install. [hiddify]

* Merge branch 'v6' [hiddify]

* Update. [hiddify]

* Add temporary_access. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Better apps in netdata. [hiddify]

* Fix block irna. [hiddify]

* Add first setup. [hiddify]

* Fix telegram issue. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Fix telegram. [hiddify]

* Add customizble telegram lib. [hiddify]

* Add customizable telegram lib. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Fix bug in update usage. [hiddify]

* Update at. [hiddify]

* Update usage in each min. [hiddify]

* Fix update usage. [hiddify]

* Update. [hiddify]

* Fix. [hiddify]

* Add stats. [hiddify]

* Add finished text. [hiddify]

* Fix stats not working. [hiddify]

* Force remove sock file. [hiddify]

* Fix bug. [hiddify]

* Fix. [hiddify]

* Fix certbot. [hiddify]

* Fix bug in domain. [hiddify]

* Fix bug in domain. [hiddify]

* Add python proxy as default proxy. [hiddify]

* Fix telegram bug. [hiddify]

* Fix netdata. [hiddify]

* Update. [hiddify]

* Fix update usage. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Merge branch 'main' into v6. [hiddify]

* Read config from hpanel, add tuic , fix sni proxy. [hiddify]

* Add json parser. [hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Update. [Hiddify]

* Remove auto update. [Hiddify]

* Update FUNDING.yml. [Hiddify]

* Merge pull request #59 from hiddify/docker. [Hiddify]

  Add Docker Support

* Update docker. [hiddify]

* Update. [hiddify]

* Merge pull request #55 from weareomid/container_support. [Hiddify]

  Container support

* Add docker-compose file. [weareomid]

* Set systemctl replacer to be active after install phase. To be used by run scripts. [weareomid]

* Add initial version of the dockerfile. [weareomid]

* Fix , [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update FUNDING.yml. [Hiddify]

* Add stats. [hiddify]

* Fix bug in log. [hiddify]

* Update hiddify proxy. [hiddify]

* Fix bug. [hiddify]

* Change default site to wikipedia. [hiddify]

* Fix big url. [hiddify]

* Making block ir sites as experimental. [hiddify]

* Fix limit time. [hiddify]

* Optimize repo size. [hiddify]

* Add files via upload. [Hiddify]

* Delete ios_shadow.gif. [Hiddify]

* Fix. [hiddify]

* Revert all configs. [hiddify]

* Fix typo. [hiddify]

* Fix typo. [hiddify]

* Update FUNDING.yml. [Hiddify]

* Update FUNDING.yml. [Hiddify]

* Update FUNDING.yml. [Hiddify]

* Rename FUNDING.md to FUNDING.yml. [Hiddify]

* Create FUNDING.md. [Hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Fix vless in desktop. [Hiddify]

* Update CONTRIBUTING.md. [Hiddify]

* Fix def link problem. [hiddify]

* Update. [hiddify]

* Fix all configs. [hiddify]

* Add grpc fake cdn. [hiddify]

* Force update configs. [hiddify]

* Add fake cdn domain. [hiddify]

* Remove alpn in vmess. [hiddify]

* Fix. [hiddify]

* Disable showing proxy all sites when block ir sites. [hiddify]

* Disable iran sites to be accessed. [hiddify]

* Fix typo. [hiddify]

* Fix hiddify proxy link. [hiddify]

* Fix speed test link. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Remove doh. [hiddify]

* Update. [hiddify]

* Remove sni proxy. [hiddify]

* Fix name. [hiddify]

* Do not use proxy for your site. [hiddify]

* Fix. [hiddify]

* Fix compatibility issue. [hiddify]

* Fix compatibility support. [hiddify]

* Fix dns over https. [hiddify]

* Remove old clash. [hiddify]

* Remove complete unused configs. [hiddify]

* Remove useless configs. [hiddify]

* Fix dns server for clash normal. [hiddify]

* Fix bug. [hiddify]

* Remove useless configs. [hiddify]

* Fix lite normal all. [hiddify]

* Fix normal clash issue. [hiddify]

* Fix  clash links. [hiddify]

* Update meta proxies. [hiddify]

* Always use sslip.io domain. [hiddify]

* Show fake site in top. [hiddify]

* Change default fake tls domain. [hiddify]

* Check resolve ip of domain. [hiddify]

* Fix redirect. [hiddify]

* Revert vmess disable by default. [hiddify]

* Update CONTRIBUTING.md. [Hiddify]

* Create CONTRIBUTING.md. [Hiddify]

* Force update clash profiles. [hiddify]

* Fix clash link. [hiddify]

* V5. [Hiddify]

  V5

* Fix config dir. [hiddify]

* Disable ss by default. [hiddify]

* Fix bugs. [hiddify]

* Fix default site. [hiddify]

* Update proxy header. [hiddify]

* Update multi domain. [hiddify]

* Change hiddify version. [hiddify]

* Fix links. [hiddify]

* Update. [hiddify]

* Add option to diable faketls protocols. [hiddify]

* Remove user info. [hiddify]

* Add hiddify panel. [hiddify]

* Merge branch 'hiddify_panel' into v5. [hiddify]

* Hiddify panel. [hiddify]

* Update yaml file. [hiddify]

* New config model. [hiddify]

* Add disabled configs. [hiddify]

* New config format. [hiddify]

* Update links. [hiddify]

* Fix telegram. [hiddify]

* Fixnginx sni-proxyy.conf file. [hiddify]

* Fix hiddify.conf file. [hiddify]

* Great update for v5! [hiddify]

* Update admin_ui.py. [Hiddify]

* Merge pull request #23 from hiddify/add-license-1. [Hiddify]

  Create LICENSE

* Create LICENSE. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Update create_domain.md. [Hiddify]

* Update create_domain.md. [Hiddify]

* Make both links to IP. [hiddify]

* Fix bug. [hiddify]

* Fix bug. [hiddify]

* Fix typo. [hiddify]

* Fix typo. [hiddify]

* Disable http proxy and revert certbot. [hiddify]

* Fix iran sites. [hiddify]

* Add block Iran sites. [hiddify]

* Update. [hiddify]

* Prevent dns leaking. [hiddify]

* Fix some dependencies. [hiddify]

* Merge pull request #21 from hiddify/fix-nginx-cert. [Hiddify]

  Fix nginx cert

* Fix certbot. [hiddify]

* Fix certbot. [hiddify]

* Add more info on status. [hiddify]

* Fix not commited files. [hiddify]

* Fix pip not working in some systems. [hiddify]

* Fix port 80. [hiddify]

* Remove videos. [hiddify]

* Update. [hiddify]

* Update. [hiddify]

* Fix ssl in trojan-go. [hiddify]

* Fix dash. [hiddify]

* Update oracle button. [hiddify]

* Update. [hiddify]

* Add url. [hiddify]

* Update description. [hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Add files via upload. [Hiddify]

* Add files via upload. [Hiddify]

* Update README.md. [Hiddify]

* Update dash. [hiddify]

* Add cpu info, add some new configs. [hiddify]

* Fix bug in lite.yml. [hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Add files via upload. [Hiddify]

* Create .gitkeep. [Hiddify]

* Create font-awesome.css. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Fix ios. [Hiddify]

* Fix clash link. [hiddify]

* Update ui. [hiddify]

* Updating clash configs and Site. [hiddify]

* Fix clash meta ws no cdn links. [hiddify]

* Fix clash links. [hiddify]

* Improve performance by removing nginx sni proxy. [hiddify]

* Fix links. [hiddify]

* Merge branch 'main' of github.com:hiddify/hiddify-config. [hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Add CDN and normal links. [hiddify]

* Update hiddify proxy lonk. [hiddify]

* Update links. [hiddify]

* Update ss fake tls link. [hiddify]

* Add restart. [hiddify]

* Merge pull request #15 from hiddify/v3. [Hiddify]

  add status

* Add status. [hiddify]

* Merge pull request #14 from hiddify/v3. [Hiddify]

* Add button for all links. [hiddify]

* Add xray multi-config with verified configs. [hiddify]

* Fix bug. [hiddify]

* Add xray multi protocol. [hiddify]

* Add xray. [Hiddify]

* Fix typo. [Hiddify]

* Update reverse log. [Hiddify]

* Fix log-path after change domain. [Hiddify]

* Fix problem with restarting hiddify admin service. [Hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Fix finishing script. [Hiddify]

* Update. [Hiddify]

* Fix scroll to end. [Hiddify]

* Fix update log. [Hiddify]

* Add x frame for log. [Hiddify]

* Fix auto referesh logs. [Hiddify]

* Update. [Hiddify]

* Fix typo. [Hiddify]

* Add log frame. [Hiddify]

* Fix install. [Hiddify]

* Fix bug. [Hiddify]

* Fix reinstall link. [Hiddify]

* Add apply_config. [Hiddify]

* Fix config. [Hiddify]

* Fix bug. [Hiddify]

* Update to os.system. [Hiddify]

* Update update. [Hiddify]

* Disable cache in logs. [Hiddify]

* Fix typo. [Hiddify]

* Change install run stracture. [Hiddify]

* Add complete logs, add uninstall services. [Hiddify]

* Adding log. [Hiddify]

* Adding update from ui, and view log. [Hiddify]

* Merge branch 'main' of https://github.com/hiddify/hiddify-config into main. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Update user page. [Hiddify]

* Adding speed test in client page. [Hiddify]

* Add speedtest. [Hiddify]

* Add speed test. [Hiddify]

* Update README.md. [Hiddify]

* Update index.tpl. [Hiddify]

* Update run.sh. [Hiddify]

* Update config.json.template. [Hiddify]

* Update index.html. [Hiddify]

* Update index.html. [Hiddify]

* Update install.sh. [Hiddify]

* Fix bug in clash link. [Hiddify]

* Update index.tpl. [Hiddify]

* Update index.tpl. [Hiddify]

* Update index.tpl. [Hiddify]

* Update admin_ui.py. [Hiddify]

* Update simple_web.py.template. [Hiddify]

* Update run.sh. [Hiddify]

* Update run.sh. [Hiddify]

* Update config.tpl. [Hiddify]

* Update result.tpl. [Hiddify]

* Update admin_ui.py. [Hiddify]

* Update blocked-sites.yml. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Rename run.py to run.sh. [Hiddify]

* Update simple_web.py.template. [Hiddify]

* Update README.md. [Hiddify]

* Upgrade nginx max connection. [Hiddify]

* Fix bug. [Hiddify]

* Fix typo. [Hiddify]

* Fix bool val. [Hiddify]

* Fix admin ui not wokring. [Hiddify]

* Update. [Hiddify]

* Fix trojan installation. [Hiddify]

* Fix bug. [Hiddify]

* Fix typo. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Add temporary link description. [Hiddify]

* Update. [Hiddify]

* Update admin ui. [Hiddify]

* Update admin. [Hiddify]

* Fix checkbox. [Hiddify]

* Update ltr. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Fix path. [Hiddify]

* Admin. [Hiddify]

* Fix bug. [Hiddify]

* Fix config reader. [Hiddify]

* Fix bug. [Hiddify]

* Add admin ui. [Hiddify]

* Fix. [Hiddify]

* Update wget. [Hiddify]

* Reload daemon. [Hiddify]

* Update yes. [Hiddify]

* Update go installation. [Hiddify]

* Update go version. [Hiddify]

* Disable blacklist localhost ip. [Hiddify]

* Add apt update. [Hiddify]

* Add different setup of telegram proxy. [Hiddify]

* Fix bugs in MTProxy. [Hiddify]

* Fix domain name. [Hiddify]

* Update to gcc10 for mtproxy. [Hiddify]

* Fix bug. [Hiddify]

* Speed up mtproxy. [Hiddify]

* Update telegram proxy. [Hiddify]

* Fix bug in disable log. [Hiddify]

* Update arvan ip list. [Hiddify]

* Fix permission. [Hiddify]

* Update android link. [Hiddify]

* Disable need restart message. [Hiddify]

* Add update script. [Hiddify]

* Add update script. [Hiddify]

* Fix update. [Hiddify]

* Update telegram proxy for higher performance. [Hiddify]

* Fix using existing vcn. [Hiddify]

* Update. [Hiddify]

* Use existing vcn. [Hiddify]

* Use existing network if exist. [Hiddify]

* Update to hiddify proxy application. [Hiddify]

* Fix bug. [Hiddify]

* Update. [Hiddify]

* Change  ip. [Hiddify]

* به روز رسانی نصب. [Hiddify]

* به روز رسانی. [Hiddify]

* Update web. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Update. [Hiddify]

* Nginx. [Hiddify]

* Update. [Hiddify]

* Add setup ui. [Hiddify]

* Update clash link with name. [Hiddify]

* Force global mode in clash all. [Hiddify]

* Add sslip alternative. [Hiddify]

* Update. [Hiddify]

* Update ui. [Hiddify]

* Update ui. [Hiddify]

* Update. [Hiddify]

* Update ui. [Hiddify]

* Update ui. [Hiddify]

* Add popper. [Hiddify]

* Add comment. [Hiddify]

* Disable ipv6 by default. [Hiddify]

* Disable ipv6 to avoid issues. [Hiddify]

* Avoid duplicate iptable rules. [Hiddify]

* Override if exist. [Hiddify]

* Show read configs. [Hiddify]

* Reload all daemon. [Hiddify]

* Add trojan link. [Hiddify]

* Add trojan to clash configs. [Hiddify]

* Change ports. [Hiddify]

* Fix trojan-go. [Hiddify]

* Add support for trojan. [Hiddify]

* Fix ios client. [Hiddify]

* Merge pull request #7 from grimpenmire/main. [Hiddify]

  Add trojan-go support

* Add trojan-go support. [Grimpen Mire]

* Change url provider to sslip.io. [Hiddify]

* Update clash. [Hiddify]

* Update. [Hiddify]

* Update readme. [Hiddify]

* Add vultr. [Hiddify]

* Update. [Hiddify]

* Firewall fix dns response. [Hiddify]

* Update firewall. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Add description for hetzner and oracle. [Hiddify]

* Update readme. [Hiddify]

* Bash. [Hiddify]

* Update permission. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Set timezone to tehran. [Hiddify]

* Update cron. [Hiddify]

* Fix typo. [Hiddify]

* Add noninteractive mode. [Hiddify]

* Fix typo. [Hiddify]

* Update cron. [Hiddify]

* Fix bug. [Hiddify]

* If update. [Hiddify]

* Remoe update. [Hiddify]

* Fix bug. [Hiddify]

* Add proxy link for two hour to the default site. [Hiddify]

* Update. [Hiddify]

* Add url link. [Hiddify]

* Add temporary url to get proxy link. [Hiddify]

* Add auto update. [Hiddify]

* Add auto update script. [Hiddify]

* Update white space. [Hiddify]

* Add high performance boot volume. [Hiddify]

* Update. [Hiddify]

* Make iptables rules permanent. [Hiddify]

* Add one click setup for oracle. [Hiddify]

* Add oracle deploy button. [Hiddify]

* Upfate. [Hiddify]

* Add enable firewall. [Hiddify]

* Update. [Hiddify]

* Remove domain need. [Hiddify]

* Fully automated setup. [Hiddify]

* Support arm64. [Hiddify]

* Update README. [Hiddify]

* Add arm support for v2ray. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Fix bugs. [Hiddify]

* Fix not exist log. [Hiddify]

* Fix typo. [Hiddify]

* Add today, relative date, range. [Hiddify]

* Add per hour information also. [Hiddify]

* Update. [Hiddify]

* Update help image. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Fix appr. [Hiddify]

* Add link to the help page. [Hiddify]

* Remove not needed redirect. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Remove not needed share links. [Hiddify]

* Update redirect. [Hiddify]

* Update applications download links. [Hiddify]

* Add update instruction. [Hiddify]

* Remove help/index.html at the end of help page. [Hiddify]

* Update. [Hiddify]

* Update web. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Update qr code. [Hiddify]

* Update qrcode. [Hiddify]

* Update qrcode. [Hiddify]

* Update qrcode. [Hiddify]

* Fix qrcode. [Hiddify]

* Fix qrcode. [Hiddify]

* Change color. [Hiddify]

* Add qr code. [Hiddify]

* Add qrcode. [Hiddify]

* Add qrcode. [Hiddify]

* Add share link for clash links. [Hiddify]

* Update custom aggregator. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Update. [Hiddify]

* Add default env variable to simplify update. [Hiddify]

* Add full log. [Hiddify]

* Update log to folder layout. [Hiddify]

* Update comment for cdn_name. [Hiddify]

* Get realip behind cdn. [Hiddify]

* Upsate. [Hiddify]

* Update. [Hiddify]

* Update users. [Hiddify]

* Add env. [Hiddify]

* Update. [Hiddify]

* Update users. [Hiddify]

* Update user info. [Hiddify]

* Fix aggregating users. [Hiddify]

* Add json out. [Hiddify]

* Fix unique visitors. [Hiddify]

* Update readme. [Hiddify]

* Fix bug in vmess. [Hiddify]

* Update cron. [Hiddify]

* Fix cron bug. [Hiddify]

* Remove bandwith since is not correct. [Hiddify]

* Update. [Hiddify]

* Fix bugs in users add unique visitors. [Hiddify]

* Fix bug. [Hiddify]

* Add monitoring. [Hiddify]

* Add update if installed. [Hiddify]

* Fix bug in vmess link for ios. [Hiddify]

* Merge pull request #5 from h4mid007/patch-1. [Hiddify]

  Update index.html

* Update index.html. [Hamidreza]

  fixing wrong uuid in vmess link (f1f1b4c7-33e7-be38-4903-70d4bdf65539)

* Fix vmess issue. [Hiddify]

* Fix semi. [Hiddify]

* Update readme. [Hiddify]

* Fix comment bug. [Hiddify]

* Update ss azure template. [Hiddify]

* Fix azure vm. [Hiddify]

* Add parameter support in download_install.sh. [Hiddify]

* Fix ss custom domain. [Hiddify]

* Add description for env file. [Hiddify]

* REMOVE CLOUD_PROVIDER VARIABLE since it is useless at this time. [Hiddify]

* Fix error. [Hiddify]

* Update redirect. [Hiddify]

* Add redirect link. [Hiddify]

* Use local html and clash files. [Hiddify]

* Kill nginx before certbot. [Hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Fix bug. [Hiddify]

* Update install.sh. [Hiddify]

* Update README.md. [Hiddify]

* Merge pull request #4 from hiddify/v2. [Hiddify]

  V2

* Merge branch 'v2' of https://github.com/hiddify/hiddify-config into v2. [Hiddify]

* Update README.md. [Hiddify]

* Update readme. [Hiddify]

* Update readme. [Hiddify]

* Update readme. [Hiddify]

* Update readme. [Hiddify]

* Update readme. [Hiddify]

* Update. [Hiddify]

* Change all to template. [Hiddify]

* Update readme. [Hiddify]

* Force sudo. [Hiddify]

* Update. [Hiddify]

* Fix bug. [Hiddify]

* Update. [Hiddify]

* Add new version. [Hiddify]

* Add webpage to local repository. [Hiddify]

* Merge pull request #2 from grimpenmire/main. [Hiddify]

  Fix upstream github url for clash

* Fix upstream github url for clash. [Grimpen Mire]

* Update only_iran.yml. [Hiddify]

* Update only_iran.yml. [Hiddify]

* Create only_iran.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update web.conf. [Hiddify]

* Update sni-proxy.conf. [Hiddify]

* Update config.json. [Hiddify]

* Update common.conf. [Hiddify]

* Update common.conf. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update all.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update web.conf. [Hiddify]

* Update install.sh. [Hiddify]

* Update all.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update replace.conf. [Hiddify]

* Update config.json. [Hiddify]

* Update install.sh. [Hiddify]

* Create config.json. [Hiddify]

* Create install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Delete google-bbr.sh. [Hiddify]

* Delete shadowsocks-telegram directory. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update sni-proxy.conf. [Hiddify]

* Update install.sh. [Hiddify]

* Create signal.conf. [Hiddify]

* Update common.conf. [Hiddify]

* Update common.conf. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update ss-faketls.service. [Hiddify]

* Update config-v2ray.json. [Hiddify]

* Update ss-v2ray.service. [Hiddify]

* Update install.sh. [Hiddify]

* Delete setup-ss.sh. [Hiddify]

* Delete nginx-web.conf. [Hiddify]

* Delete nginx-sni-proxy.conf. [Hiddify]

* Delete sysctl.conf. [Hiddify]

* Update sni-proxy.conf. [Hiddify]

* Update install.sh. [Hiddify]

* Update ss-azure-template.json. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update mtproxy.service. [Hiddify]

* Create install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Create google-bbr.sh. [Hiddify]

* Create sysctl.conf. [Hiddify]

* Create install.sh. [Hiddify]

* Create install.sh. [Hiddify]

* Update install.sh. [Hiddify]

* Create install.sh. [Hiddify]

* Update common.conf. [Hiddify]

* Update web.conf. [Hiddify]

* Create replace.conf. [Hiddify]

* Create sni-proxy.conf. [Hiddify]

* Create web.conf. [Hiddify]

* Create common.conf. [Hiddify]

* Create install.sh. [Hiddify]

* Update nginx-web.conf. [Hiddify]

* Update normal.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Delete tmp-blocked-sites.yml. [Hiddify]

* Delete open-sites.yml. [Hiddify]

* Delete iran-sites.yml. [Hiddify]

* Delete blocked-sites.yml. [Hiddify]

* Delete ads-sites.yml. [Hiddify]

* Update open-sites.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Create tmp-blocked-sites.yml. [Hiddify]

* Create ads-sites.yml. [Hiddify]

* Create blocked-sites.yml. [Hiddify]

* Create iran-sites.yml. [Hiddify]

* Create open-sites.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update iran-sites.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Create ads-sites.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update open-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update tmp-blocked-sites.yml. [Hiddify]

* Update open-sites.yml. [Hiddify]

* Create blocked-sites.yml. [Hiddify]

* Create open-sites.yml. [Hiddify]

* Create tmp-blocked-sites.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite-meta.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Create lite-meta.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update nginx-web.conf. [Hiddify]

* Update config-v2ray.json. [Hiddify]

* Update setup-ss.sh. [Hiddify]

* Create sysctl.conf. [Hiddify]

* Update setup-ss.sh. [Hiddify]

* Update setup_telegram.sh. [Hiddify]

* Update setup_telegram.sh. [Hiddify]

* Update setup-ss.sh. [Hiddify]

* Create .gitkeep. [Hiddify]

* Update lite.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update normal.yml. [Hiddify]

* Update ss-azure-template.json. [Hiddify]

* Update setup-ss-tg.sh. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update setup_telegram.sh. [Hiddify]

* Update setup-ss-tg.sh. [Hiddify]

* Create setup-ss-tg.sh. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update setup-ss.sh. [Hiddify]

* Update ss-azure-template.json. [Hiddify]

* Update ss-azure-template.json. [Hiddify]

* Update README.md. [Hiddify]

* Create ss-azure-template.json. [Hiddify]

* Update nginx-sni-proxy.conf. [Hiddify]

* Update setup-ss.sh. [Hiddify]

* Update nginx-web.conf. [Hiddify]

* Update config-faketls.json. [Hiddify]

* Update config-v2ray.json. [Hiddify]

* Update nginx-sni-proxy.conf. [Hiddify]

* Update nginx-web.conf. [Hiddify]

* Create setup-ss.sh. [Hiddify]

* Create ss-faketls.service. [Hiddify]

* Create ss-v2ray.service. [Hiddify]

* Update config-v2ray.json. [Hiddify]

* Create nginx-sni-proxy.conf. [Hiddify]

* Create nginx-web.conf. [Hiddify]

* Create config-faketls.json. [Hiddify]

* Delete config-ss-faketls.json. [Hiddify]

* Create config-ss-faketls.json. [Hiddify]

* Create config-v2ray.json. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update nginx-sni-proxy.conf. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update lite.yml. [Hiddify]

* Create nginx-sni-proxy.conf. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update all.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update setup_telegram.sh. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Add TCP congestion control algorithm for speed up. [Hiddify]

* Create google-bbr.sh. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update normal.yml. [Hiddify]

* Update lite.yml. [Hiddify]

* Update all.yml. [Hiddify]

* Update nginx.conf. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update README.md. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Organizing folders. [hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Update gost-vm-azure-template.json. [Hiddify]

* Create gost-vm-azure-template.json. [Hiddify]

* Update clash_url.py. [Hiddify]

* Update setup_gost.sh. [Hiddify]

* Create setup_gost.sh. [Hiddify]

* Create gost.service. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Update setup_telegram.sh. [Hiddify]

* Update README.md. [Hiddify]

* Create setup_telegram.sh. [Hiddify]

* Update README.md. [Hiddify]

* Update telegram-vm-azure-template.json. [Hiddify]

* Create test.json. [Hiddify]

* Update README.md. [Hiddify]

* Update README.md. [Hiddify]

* Create telegram-vm-azure-template.json. [Hiddify]

* Update clash_url.py. [Hiddify]

* Update gost-systemd.service. [Hiddify]

* Update clash.yml. [Hiddify]

* Update gost-systemd.service. [Hiddify]

* Update gost-systemd.service. [Hiddify]

* Update clash_url.py. [hiddify]

* Update clash_url.py. [hiddify]

* Update clash_url.py. [hiddify]

* Update gost-systemd.service. [hiddify]

* Create clash_url.service. [hiddify]

* Create clash_url.py. [hiddify]

* Create clash.yml. [hiddify]

* Update gost-systemd.service. [hiddify]

* Create mtproto-cloud-init.yml. [hiddify]

* Create mtproxy.service. [hiddify]

* Update gost-systemd.service. [hiddify]

* Update gost-cloud-init.yml. [hiddify]

* Create gost-cloud-init.yml. [hiddify]

* Create gost. [hiddify]

* Update gost-systemd.service. [hiddify]

* Create gost-systemd.service. [hiddify]

* Update mtproto.yml. [hiddify]

* Create mtproto.yml. [hiddify]

* Initial commit. [hiddify]
