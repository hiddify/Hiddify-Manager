#!/bin/sh
# Run by usque after each connect (--on-connect): tells daemon.sh that Cloudflare accepted the connection.
: >/run/hiddify-warp/connected
