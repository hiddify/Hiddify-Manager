#!/bin/bash
# ExecStart of hiddify-core.service.
#
# --state-file (hiddify-core 6.3+) is how reload_core.sh learns what the core did with a reload. An older core, which stays
# when an update could not be downloaded, does not start with a flag it does not know.
core=/opt/hiddify-manager/services/hiddify-core/hiddify-core
state=/run/hiddify-core.state.json

rm -f "$state" # of the process before this one
args=(srun -c /opt/hiddify-manager/generated/hiddify-core.json)
if "$core" srun --help 2>/dev/null | grep -q -- '--state-file'; then
    args+=(--state-file "$state")
fi
exec "$core" "${args[@]}"
