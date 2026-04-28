# Workaround for Nomad's macOS CPU-fingerprint bug:
# https://github.com/hashicorp/nomad/issues/12877
#
# Without this, `cpu.totalcompute=0` and any job that asks for `cpu`
# fails to place with `DimensionExhausted={cpu: 1}`. 8000 MHz is a
# generous overcommit suitable for dev on an Apple-Silicon laptop.

client {
  cpu_total_compute = 8000
}
