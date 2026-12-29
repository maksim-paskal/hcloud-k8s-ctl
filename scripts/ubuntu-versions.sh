#!/usr/bin/env bash

# Copyright paskal.maksim@gmail.com
#
# Licensed under the Apache License, Version 2.0 (the "License")
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
set -ex
export DEBIAN_FRONTEND=noninteractive

apt update
apt install -y apt-transport-https ca-certificates curl software-properties-common

curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
# the same signing key is used for all repos, take it from the latest stable one
K8S_LATEST=$(curl -fsSL https://dl.k8s.io/release/stable.txt | cut -d. -f1,2)
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_LATEST}/deb/Release.key" | gpg --dearmor -o /usr/share/keyrings/kubernetes-archive-keyring.gpg

cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.30.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.31.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.31/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.32.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.32/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.33.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.33/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.34.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.34/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/kubernetes-v1.35.list
deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.35/deb/ /
EOF
cat <<EOF >/etc/apt/sources.list.d/docker.list
deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable
EOF

apt update
apt-cache madison docker-ce containerd.io kubelet
# fail if the kubernetes signing key embedded in common-install.sh is expired or expires within 90 days,
# this is the key that nodes install with, the one downloaded above can be newer
K8S_EMBEDDED=$(mktemp)
awk '/^# add kubernetes gpg key$/ { s = 1; next } s && /^echo / { print $2; exit }' /app/scripts/common-install.sh | base64 -d > "$K8S_EMBEDDED"
K8S_INFO=$(gpg --with-colons --show-keys "$K8S_EMBEDDED")
if ! grep -q '^pub:' <<<"$K8S_INFO"; then
  echo "ERROR: no primary key found in the kubernetes key embedded in common-install.sh" >&2
  exit 1
fi
K8S_EXPIRES=$(awk -F: '$1 == "pub" { print $7; exit }' <<<"$K8S_INFO")
if [ -z "$K8S_EXPIRES" ]; then
  echo "WARNING: the kubernetes key embedded in common-install.sh does not expire"
elif [ "$K8S_EXPIRES" -lt "$(( $(date +%s) + 90 * 24 * 3600 ))" ]; then
  echo "ERROR: the kubernetes key embedded in common-install.sh expires $(date -u -d "@$K8S_EXPIRES" +%F), within 90 days or already expired" >&2
  exit 1
fi
gpg --list-options show-sig-expire "$K8S_EMBEDDED"