#!/bin/bash
# k3s töösõlm: liitub serveriga samal tokenil
curl -sfL https://get.k3s.io | K3S_URL='https://${server}:6443' K3S_TOKEN='${token}' sh -
