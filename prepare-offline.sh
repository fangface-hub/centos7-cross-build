#!/usr/bin/env bash
set -euxo pipefail

dnf -y install dnf-plugins-core epel-release
dnf config-manager --set-enabled powertools
dnf -y install \
  gcc gcc-c++ make bison flex texinfo help2man \
  gmp-devel mpfr-devel libmpc-devel \
  git curl wget tar xz bzip2 unzip \
  file patch perl python3 python3-devel rsync \
  ncurses-devel libtool automake autoconf gperf \
  findutils diffutils which
dnf clean all

mkdir -p /build /root/src
cd /build
ct_tar=crosstool-ng-1.25.0.tar.xz
curl -fsSL --connect-timeout 20 "http://crosstool-ng.org/download/crosstool-ng/${ct_tar}" -o "${ct_tar}" \
  || curl -fsSL "https://github.com/crosstool-ng/crosstool-ng/releases/download/crosstool-ng-1.25.0/${ct_tar}" -o "${ct_tar}"
tar xJf "${ct_tar}"
rm -f "${ct_tar}"
cd crosstool-ng-1.25.0
./configure --prefix=/usr/local
make -j"$(nproc)"
make install

sed -i 's/\r$//' /tmp/crosstool-ng.config
cp /tmp/crosstool-ng.config /build/offline-prepared.config
mkdir -p /build/ct-ng-work
cd /build/ct-ng-work
cp /build/offline-prepared.config defconfig
DEFCONFIG=defconfig ct-ng defconfig
test "$(ct-ng show-tuple)" = x86_64-centos7-linux-gnu
for setting in \
  'CT_ALLOW_BUILD_AS_ROOT_SURE=y' \
  'CT_KERNEL_LINUX=y' \
  'CT_LINUX_V_3_10=y' \
  'CT_BINUTILS_V_2_26=y' \
  'CT_LIBC_GLIBC=y' \
  'CT_GLIBC_V_2_17=y' \
  'CT_GCC_V_4_9=y' \
  'CT_CC_LANG_CXX=y' \
  'CT_LOCAL_TARBALLS_DIR="${HOME}/src"' \
  'CT_SAVE_TARBALLS=y' \
  'CT_ZLIB_VERSION="1.2.12"'; do
    grep -Fx "$setting" .config
done
curl -fL --retry 3 -o /root/src/zlib-1.2.12.tar.gz \
  https://www.zlib.net/fossils/zlib-1.2.12.tar.gz
echo 'cc2366fa45d5dfee1f983c8c51515e0cff959b61471e2e8d24350dea22d3f6fcc50723615a911b046ffc95f51ba337d39ae402131a55e6d1541d3b095d6c0a14  /root/src/zlib-1.2.12.tar.gz' \
  | sha512sum -c -
if ct-ng source; then :; else
    status=$?
    if [ -f build.log ]; then tail -n 100 build.log; fi
    exit "$status"
fi

cd /
rm -rf /build/crosstool-ng-1.25.0 /build/ct-ng-work /opt/x86_64-centos7-linux-gnu
rm -f /tmp/crosstool-ng.config /tmp/prepare-offline.sh
