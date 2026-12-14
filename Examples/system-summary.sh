#!/bin/sh
# A simple example of a trusted, read-only, finite custom panel.
printf 'UPTIME\n'
/usr/bin/uptime
printf '\nDISK\n'
/bin/df -h /
