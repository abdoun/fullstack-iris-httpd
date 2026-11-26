#!/bin/sh
# Runs automatically after InterSystems IRIS starts (iris-main --after).
# Imports/compiles every .cls in /opt/iris-cls and registers the REST web app.
set -eu

CLS_DIR=/opt/iris-cls
API_FILE="$CLS_DIR/OrdersRestApi.cls"

DISPATCH=$(sed -n 's/^Class[[:space:]]\{1,\}\([^[:space:]]\{1,\}\).*/\1/p' "$API_FILE" 2>/dev/null | head -n 1 || true)
if [ -z "$DISPATCH" ]; then
    DISPATCH="OrdersRestApi"
fi

sed "s|__DISPATCH_CLASS__|$DISPATCH|g" /scripts/init.isc.template > /tmp/iris-init.isc

echo ">>> IRIS startup init: classes in $CLS_DIR, REST dispatch=$DISPATCH"
iris terminal IRIS < /tmp/iris-init.isc
