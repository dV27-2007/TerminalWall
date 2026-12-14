# Actual local performance observations

Measured during rc.1 preparation on an Apple Silicon M4 Pro MacBook Pro, macOS 27.0.1 (26A434). The source build was rc.1; no installed owner application was overwritten. This is a short process observation, not a battery-life or sustained energy benchmark.

Method: five-second warmup; management window closed; Classic terminal sampling at 1 second and Docker at 20 seconds. CPU is the change in cumulative process CPU time divided by elapsed wall time, expressed as a percentage of **one core**. RSS is ps resident memory at the end. Persistent processes present throughout the interval are listed. Short-lived capture clients, Docker CLI attempts, GPU/WindowServer work and some transient helpers are not fully represented.

Active observation: **20.079 seconds**.

| Process | Mean CPU, one core | RSS |
|---|---:|---:|
| TerminalWall | 1.295% | 89.20 MiB |
| collector | 0.398% | 13.67 MiB |
| tmux | 0.100% | 4.34 MiB |
| btop | 1.046% | 12.50 MiB |
| sh | 0.050% | 1.78 MiB |

After applying an empty widget layout and allowing cleanup: **15.088 seconds**.

| Process | Mean CPU, one core | RSS |
|---|---:|---:|
| TerminalWall | 0.265% | 92.67 MiB |
| collector | 0.133% | 13.67 MiB |

The empty-layout check verified no tmux or btop remained in this isolated runtime. Other apps and the owner's existing installed runtime were present; the machine was not a controlled benchmark lab. No energy, battery, fan-noise, thermal or long-duration leak measurement is claimed. Do not compare these short measurements as a general speed ranking.

Implementation measures: one shared collector; provider-identity sharing; output limits; stale/fresh timestamps; cached atomic snapshots; coalesced timers; heartbeat leases; explicit cleanup; fsync for durable configuration rather than every transient snapshot. These are design properties, not fabricated disk-write counts.

Reproduce:

```sh
python3 scripts/measure-performance.py /absolute/path/to/build /tmp/terminalwall-performance.json
```

Requires a graphical session and optional btop/tmux for the Classic part. It creates a private disposable runtime, never records command output in its report, applies an empty layout to verify cleanup and terminates its own app. Review the exact OS/hardware, intervals, provider availability and exclusions alongside any number quoted publicly.
