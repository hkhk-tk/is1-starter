#!/usr/bin/env bash
# Otsib Google Cloudi projektist ressursse, mis kulutavad krediiti ka siis, kui sa neid enam ei kasuta.
# Käivita praktikumi lõpus control node'il pärast käsku terragrunt run --all destroy.
#
# Kasutus:
#   bash gcp-leftovers.sh                 # projekt, mis on gcloud'is praegu valitud
#   bash gcp-leftovers.sh -p minu-projekt
#
# Väljumiskood: 0 = tasulisi jääke pole, 1 = leiti midagi (vt "KULU" read), 2 = mõni päring kukkus
# (õigused või võrk), seega tulemus pole usaldusväärne.
# "INFO" read on odavad või tasuta asjad (state'i hoidla). Need ei mõjuta väljumiskoodi.
set -uo pipefail

PROJECT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -p|--project) PROJECT="${2:?projekti nimi puudub}"; shift 2 ;;
        -h|--help) sed -n "2,11p" "$0"; exit 0 ;;
        *) echo "Tundmatu argument: $1" >&2; exit 2 ;;
    esac
done

command -v gcloud > /dev/null || { echo "gcloud puudub (https://cloud.google.com/sdk/docs/install)" >&2; exit 2; }
[[ -n "$PROJECT" ]] || PROJECT=$(gcloud config get-value project 2> /dev/null)
[[ -n "$PROJECT" && "$PROJECT" != "(unset)" ]] || { echo "Projekt on valimata: gcloud config set project <projekt> või võti -p" >&2; exit 2; }
if ! gcloud projects describe "$PROJECT" --format="value(projectId)" > /dev/null 2>&1; then
    echo "Projektile $PROJECT ei pääse ligi: gcloud auth login ja proovi uuesti" >&2
    exit 2
fi
echo "Projekt: $PROJECT"

found=0
errors=0
# kontroll <KULU|INFO> <kirjeldus> <gcloud argumendid...>
kontroll() {
    local kind="$1" what="$2" out
    shift 2
    local err
    err=$(mktemp)
    if ! out=$(gcloud "$@" --project "$PROJECT" --format="value(name)" 2> "$err" < /dev/null); then
        # Kui teenuse API pole projektis lubatud, ei saa seal ka ressursse olla.
        if grep -Eqi "not enabled|has not been used|is disabled|SERVICE_DISABLED" "$err"; then
            rm -f "$err"
            echo "INFO  $what: API pole projektis lubatud, ressursse ei saa olla"
            return 0
        fi
        rm -f "$err"
        echo "VIGA  $what: päring kukkus (õigused või võrk)"
        errors=$((errors + 1))
        return
    fi
    rm -f "$err"
    [[ -n "$out" ]] || return 0
    while IFS= read -r nimi; do
        echo "$kind  $what: $nimi"
        [[ "$kind" == KULU ]] && found=$((found + 1))
    done <<< "$out"
}

kontroll KULU "Compute Engine masin" compute instances list
kontroll KULU "ketas" compute disks list
kontroll KULU "staatiline IP-aadress" compute addresses list
kontroll KULU "koormusjaoturi suunamisreegel" compute forwarding-rules list
kontroll KULU "koormusjaoturi taustateenus" compute backend-services list
kontroll KULU "Cloud NAT ruuter" compute routers list
kontroll KULU "GKE klaster" container clusters list
kontroll KULU "Cloud SQL andmebaas" sql instances list
kontroll INFO "Cloud Storage'i hoidla" storage buckets list

if [[ $errors -gt 0 ]]; then
    echo "TULEMUS: $errors päringut kukkus, tulemus pole usaldusväärne"
    exit 2
fi
if [[ $found -gt 0 ]]; then
    echo "TULEMUS: leiti $found tasulist ressurssi (KULU read), kustuta need"
    exit 1
fi
echo "TULEMUS: tasulisi jääke pole"
