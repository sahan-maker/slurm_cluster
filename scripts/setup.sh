#!/bin/bash
# =============================================================================
# setup.sh  -  the ONE command to run on every machine:   bash setup.sh
#
# It works out which machine it is on and runs the right script:
#   worker (any name except 'head')  ->  sudo bash node-setup.sh
#   head                             ->  bash head-setup.sh            (first run)
#                                        bash head-setup.sh slurm      (if slurm.conf is ready)
#
# Extra words are passed on, e.g.  bash setup.sh reboot --no-head   (on the head).
# Answers are saved in cluster.conf next to this script, so only the first
# machine asks for the IPs. Copy cluster.conf.example to cluster.conf to fill
# it in up front instead.
# =============================================================================

DIR=$(cd "$(dirname "$0")" 2>/dev/null && pwd)

# Scripts copied from a Windows PC can have CRLF line endings, which make bash
# fail with "$'\r': command not found". Fix them in place if the folder is writable.
for f in "$DIR"/*.sh "$DIR"/cluster.conf; do
  [ -f "$f" ] && grep -q $'\r' "$f" 2>/dev/null && sed -i 's/\r$//' "$f" 2>/dev/null
done

need() { [ -f "$DIR/$1" ] || { echo "[FAIL] $1 not found next to setup.sh ($DIR)." >&2; exit 1; }; }

if [ "$(hostname -s)" = "head" ]; then
  need head-setup.sh
  if [ "$EUID" -eq 0 ]; then
    echo "[FAIL] On the head run this as your normal user, without sudo:  bash $0" >&2
    exit 1
  fi
  if [ $# -gt 0 ]; then
    exec bash "$DIR/head-setup.sh" "$@"
  fi
  echo "This is the HEAD node."
  echo "  1) Set up the cluster (SSH, time, hosts, Slurm packages, munge, NFS)"
  echo "  2) Start Slurm (copy slurm.conf to the nodes, start the daemons)"
  echo "  3) Reboot the worker nodes"
  DEFAULT=1
  { [ -s /etc/slurm/slurm.conf ] || [ -s "$DIR/slurm.conf" ]; } && command -v sinfo >/dev/null && DEFAULT=2
  read -r -p "Choose [${DEFAULT}]: " CH
  case "${CH:-$DEFAULT}" in
    1) exec bash "$DIR/head-setup.sh" ;;
    2) exec bash "$DIR/head-setup.sh" slurm ;;
    3) exec bash "$DIR/head-setup.sh" reboot --no-head ;;
    *) echo "Cancelled."; exit 0 ;;
  esac
else
  need node-setup.sh
  echo "This is a WORKER node ($(hostname -s)). Running node-setup.sh ..."
  if [ "$EUID" -eq 0 ]; then
    exec bash "$DIR/node-setup.sh" "$@"
  fi
  exec sudo bash "$DIR/node-setup.sh" "$@"
fi
