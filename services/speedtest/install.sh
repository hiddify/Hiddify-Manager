# Only once: this runs on every boot and update, and rewriting it would cut a speed test that is downloading it
[ "$(stat -c %s downloading 2>/dev/null)" = 31457280 ] || head -c 30m </dev/urandom >downloading
